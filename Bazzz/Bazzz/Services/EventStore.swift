import CloudKit
import Foundation
import Observation
import OSLog
import SwiftData

@MainActor
@Observable
final class EventStore: EventStoreProtocol {
    private(set) var events: [SleepWakeEvent] = []

    var currentState: EventType? {
        latestEvent?.eventType
    }

    var latestEvent: SleepWakeEvent? {
        events.max(by: { $0.timestamp < $1.timestamp })
    }

    private let modelContext: ModelContext
    private let cloudKitService: any CloudKitServiceProtocol
    var notificationService: (any NotificationServiceProtocol)?

    init(
        modelContext: ModelContext,
        cloudKitService: any CloudKitServiceProtocol
    ) {
        self.modelContext = modelContext
        self.cloudKitService = cloudKitService
        reload()
    }

    func add(eventType: EventType, timestamp: Date) async throws {
        let start = ContinuousClock.now

        // Check neighbors at the sorted insertion position, not just the latest event
        let sorted = events.sorted()
        if let insertionIndex = sorted.firstIndex(where: {
            $0.timestamp > timestamp
        }) {
            let prevSameType = insertionIndex > 0
                && sorted[insertionIndex - 1].eventType == eventType
            let nextSameType = sorted[insertionIndex].eventType == eventType
            if prevSameType || nextSameType {
                AppLogger.events.warning(
                    "Blocked consecutive \(eventType.rawValue) event"
                )
                throw EventStoreError.consecutiveSameType
            }
        } else if let currentState, currentState == eventType {
            // Appending after the latest event
            AppLogger.events.warning(
                "Blocked consecutive \(eventType.rawValue) event"
            )
            throw EventStoreError.consecutiveSameType
        }

        let event = SleepWakeEvent(
            timestamp: timestamp,
            eventType: eventType
        )
        let record = SleepWakeEventRecord(from: event)
        modelContext.insert(record)
        try modelContext.save()
        reload()

        let duration = ContinuousClock.now - start
        AppLogger.events.info(
            "Recorded \(eventType.rawValue) at \(timestamp) in \(duration)"
        )

        Task {
            do {
                let ckRecord = event.toCKRecord(systemFields: nil)
                let saved = try await cloudKitService.save(ckRecord)
                record.systemFields = saved.archivedSystemFields
                try? modelContext.save()
            } catch {
                AppLogger.cloudkit.error(
                    "Failed to save event to CloudKit: \(error.localizedDescription)"
                )
            }
        }

        await notificationService?.rescheduleForStateChange(
            newState: eventType,
            stateTimestamp: timestamp
        )
    }

    func edit(id: UUID, newTimestamp: Date) async throws {
        let targetID = id
        let descriptor = FetchDescriptor<SleepWakeEventRecord>(
            predicate: #Predicate { $0.eventID == targetID }
        )
        guard let record = try modelContext.fetch(descriptor).first else {
            throw EventStoreError.eventNotFound
        }

        // Capture old neighbor IDs so we can detect if the event moved
        let sortedBefore = events.sorted()
        let oldPrevID: UUID?
        let oldNextID: UUID?
        if let oldIndex = sortedBefore.firstIndex(where: { $0.id == id }) {
            oldPrevID = oldIndex > 0 ? sortedBefore[oldIndex - 1].id : nil
            oldNextID = oldIndex < sortedBefore.count - 1
                ? sortedBefore[oldIndex + 1].id : nil
        } else {
            oldPrevID = nil
            oldNextID = nil
        }

        let originalTimestamp = record.timestamp
        record.timestamp = newTimestamp
        try modelContext.save()
        reload()

        let sorted = events.sorted()
        guard let index = sorted.firstIndex(where: { $0.id == id }) else {
            record.timestamp = originalTimestamp
            try modelContext.save()
            reload()
            throw EventStoreError.eventNotFound
        }

        let eventType = sorted[index].eventType
        let prevSameType = index > 0
            && sorted[index - 1].eventType == eventType
        let nextSameType = index < sorted.count - 1
            && sorted[index + 1].eventType == eventType

        // If the event moved, check whether old neighbors now collide
        let newPrevID = index > 0 ? sorted[index - 1].id : nil
        let newNextID = index < sorted.count - 1
            ? sorted[index + 1].id : nil
        let eventMoved = newPrevID != oldPrevID || newNextID != oldNextID
        let oldNeighborsCollide: Bool
        if eventMoved, let oldPrevID, let oldNextID,
           let pi = sorted.firstIndex(where: { $0.id == oldPrevID }),
           pi + 1 < sorted.count, sorted[pi + 1].id == oldNextID {
            oldNeighborsCollide =
                sorted[pi].eventType == sorted[pi + 1].eventType
        } else {
            oldNeighborsCollide = false
        }

        if prevSameType || nextSameType || oldNeighborsCollide {
            record.timestamp = originalTimestamp
            try modelContext.save()
            reload()
            AppLogger.events.warning(
                "Rejected edit of event \(id) — would create consecutive same-type events"
            )
            throw EventStoreError.wouldViolateAlternation
        }

        AppLogger.events.info(
            "Edited event \(id) timestamp to \(newTimestamp)"
        )

        if let state = currentState, let latest = latestEvent {
            await notificationService?.rescheduleForStateChange(
                newState: state,
                stateTimestamp: latest.timestamp
            )
        }

        let event = SleepWakeEvent(
            id: id,
            timestamp: newTimestamp,
            eventType: EventType(rawValue: record.eventTypeRaw) ?? .wokeUp,
            createdAt: record.createdAt
        )
        Task {
            do {
                let ckRecord = event.toCKRecord(systemFields: record.systemFields)
                let saved = try await cloudKitService.save(ckRecord)
                record.systemFields = saved.archivedSystemFields
                try? modelContext.save()
            } catch {
                AppLogger.cloudkit.error(
                    "Failed to update event in CloudKit: \(error.localizedDescription)"
                )
            }
        }
    }

    func delete(id: UUID) async throws {
        let sorted = events.sorted()
        guard let index = sorted.firstIndex(where: { $0.id == id }) else {
            throw EventStoreError.eventNotFound
        }
        let before = index > 0 ? sorted[index - 1] : nil
        let after = index < sorted.count - 1 ? sorted[index + 1] : nil
        if let before, let after, before.eventType == after.eventType {
            AppLogger.events.warning(
                "Rejected delete of event \(id) — would create consecutive same-type events"
            )
            throw EventStoreError.wouldViolateAlternation
        }

        let targetID = id
        let descriptor = FetchDescriptor<SleepWakeEventRecord>(
            predicate: #Predicate { $0.eventID == targetID }
        )
        guard let record = try modelContext.fetch(descriptor).first else {
            throw EventStoreError.eventNotFound
        }

        let recordName = id.uuidString
        modelContext.delete(record)
        try modelContext.save()
        reload()

        AppLogger.events.info("Deleted event \(id)")

        if let state = currentState, let latest = latestEvent {
            await notificationService?.rescheduleForStateChange(
                newState: state,
                stateTimestamp: latest.timestamp
            )
        } else {
            await notificationService?.cancelAll()
        }

        Task {
            let ckRecordID = CKRecord.ID(recordName: recordName)
            try? await cloudKitService.delete(recordID: ckRecordID)
        }
    }

    func fetchAll() async throws {
        let start = ContinuousClock.now
        let ckRecords = try await cloudKitService.fetch(
            recordType: SleepWakeEvent.recordType,
            predicate: NSPredicate(value: true),
            sortDescriptors: [
                NSSortDescriptor(key: "timestamp", ascending: true)
            ]
        )
        var remoteIDs: Set<UUID> = []
        for ckRecord in ckRecords {
            guard let event = try? SleepWakeEvent(record: ckRecord) else {
                continue
            }
            remoteIDs.insert(event.id)
            let eventID = event.id
            let descriptor = FetchDescriptor<SleepWakeEventRecord>(
                predicate: #Predicate { record in record.eventID == eventID }
            )
            if let existing = try? modelContext.fetch(descriptor).first {
                existing.update(from: event)
                existing.systemFields = ckRecord.archivedSystemFields
            } else {
                let newRecord = SleepWakeEventRecord(
                    from: event,
                    systemFields: ckRecord.archivedSystemFields
                )
                modelContext.insert(newRecord)
            }
        }

        // Remove local records that no longer exist in CloudKit.
        // Only delete records with systemFields (previously confirmed on CloudKit).
        // Records without systemFields were created locally and may not have synced yet.
        let allLocalDescriptor = FetchDescriptor<SleepWakeEventRecord>()
        let allLocal = (try? modelContext.fetch(allLocalDescriptor)) ?? []
        for localRecord in allLocal where !remoteIDs.contains(localRecord.eventID) {
            if localRecord.systemFields != nil {
                modelContext.delete(localRecord)
            }
        }

        try modelContext.save()
        reload()

        let duration = ContinuousClock.now - start
        AppLogger.sync.notice(
            "Full sync complete: \(self.events.count) events in \(duration)"
        )

        if let state = currentState, let latest = latestEvent {
            await notificationService?.rescheduleForStateChange(
                newState: state,
                stateTimestamp: latest.timestamp
            )
        }
    }

    func fetchForDay(_ date: Date) -> [SleepWakeEvent] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        guard let endOfDay = calendar.date(
            byAdding: .day, value: 1, to: startOfDay
        ) else {
            return []
        }
        return events.filter { event in
            event.timestamp >= startOfDay && event.timestamp < endOfDay
        }
    }

    private func reload() {
        let descriptor = FetchDescriptor<SleepWakeEventRecord>(
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        let records = (try? modelContext.fetch(descriptor)) ?? []
        events = records.compactMap { $0.toStruct() }
    }

}

enum EventStoreError: Error, Sendable, LocalizedError {
    case consecutiveSameType
    case eventNotFound
    case wouldViolateAlternation

    var errorDescription: String? {
        switch self {
        case .consecutiveSameType:
            "Cannot record two events of the same type in a row."
        case .eventNotFound:
            "Event not found."
        case .wouldViolateAlternation:
            "This change would create two events of the same type in a row."
        }
    }
}
