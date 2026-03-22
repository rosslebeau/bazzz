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
    }

    func add(eventType: EventType, timestamp: Date) async throws {
        let start = ContinuousClock.now
        if let currentState, currentState == eventType {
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
            let ckRecord = event.toCKRecord(systemFields: nil)
            let saved = try? await cloudKitService.save(ckRecord)
            if let saved {
                record.systemFields = saved.archivedSystemFields
                try? modelContext.save()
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

        record.timestamp = newTimestamp
        try modelContext.save()
        reload()

        // Re-validate alternation after re-sort
        if !validateAlternation() {
            AppLogger.events.warning(
                "Alternation invariant violated after editing event \(id) — consecutive same-type events exist"
            )
        }

        AppLogger.events.info(
            "Edited event \(id) timestamp to \(newTimestamp)"
        )

        let event = SleepWakeEvent(
            id: id,
            timestamp: newTimestamp,
            eventType: EventType(rawValue: record.eventTypeRaw) ?? .wokeUp,
            createdAt: record.createdAt
        )
        Task {
            let ckRecord = event.toCKRecord(systemFields: record.systemFields)
            let saved = try? await cloudKitService.save(ckRecord)
            if let saved {
                record.systemFields = saved.archivedSystemFields
                try? modelContext.save()
            }
        }
    }

    func delete(id: UUID) async throws {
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
        for ckRecord in ckRecords {
            guard let event = try? SleepWakeEvent(record: ckRecord) else {
                continue
            }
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
        try modelContext.save()
        reload()

        let duration = ContinuousClock.now - start
        AppLogger.sync.info(
            "Full sync complete: \(self.events.count) events in \(duration)"
        )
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

    private func validateAlternation() -> Bool {
        let sorted = events.sorted()
        for i in 1..<sorted.count {
            if sorted[i].eventType == sorted[i - 1].eventType {
                return false
            }
        }
        return true
    }
}

enum EventStoreError: Error, Sendable {
    case consecutiveSameType
    case eventNotFound
}
