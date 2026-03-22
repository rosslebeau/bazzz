import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class SleepTrackingViewModel {
    private let eventStore: any EventStoreProtocol

    var isFirstLaunch: Bool {
        eventStore.events.isEmpty
    }

    var currentState: EventType? {
        eventStore.currentState
    }

    var latestEvent: SleepWakeEvent? {
        eventStore.latestEvent
    }

    var events: [SleepWakeEvent] {
        eventStore.events
    }

    var elapsedDuration: TimeInterval {
        guard let latest = latestEvent else { return 0 }
        return Date.now.timeIntervalSince(latest.timestamp)
    }

    var nextActionLabel: String {
        guard let state = currentState else { return "" }
        return state.opposite.label
    }

    var errorMessage: String?

    init(eventStore: any EventStoreProtocol) {
        self.eventStore = eventStore
    }

    func recordEvent(
        type: EventType,
        timestamp: Date = .now
    ) async throws {
        do {
            try await eventStore.add(eventType: type, timestamp: timestamp)
            AppLogger.events.info("Recorded \(type.rawValue)")
        } catch {
            AppLogger.events.error(
                "Failed to record \(type.rawValue): \(error.localizedDescription)"
            )
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func recordToggle(timestamp: Date = .now) async throws {
        guard let state = currentState else { return }
        try await recordEvent(type: state.opposite, timestamp: timestamp)
    }

    func editTimestamp(eventID: UUID, newTimestamp: Date) async throws {
        do {
            try await eventStore.edit(id: eventID, newTimestamp: newTimestamp)
            AppLogger.events.info("Edited event \(eventID)")
        } catch {
            AppLogger.events.error(
                "Failed to edit event \(eventID): \(error.localizedDescription)"
            )
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func deleteEvent(id: UUID) async throws {
        do {
            try await eventStore.delete(id: id)
            AppLogger.events.info("Deleted event \(id)")
        } catch {
            AppLogger.events.error(
                "Failed to delete event \(id): \(error.localizedDescription)"
            )
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func refresh() {
        // Triggers re-evaluation of computed properties by
        // accessing the store (which is @Observable)
        _ = eventStore.events
    }
}
