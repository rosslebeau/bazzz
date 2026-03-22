import Foundation
import Observation
@testable import Bazzz

@MainActor
@Observable
final class MockEventStore: EventStoreProtocol {
    var events: [SleepWakeEvent] = []
    var addCallCount = 0
    var editCallCount = 0
    var deleteCallCount = 0
    var fetchAllCallCount = 0
    var lastAddedEventType: EventType?
    var lastAddedTimestamp: Date?
    var shouldThrow = false

    var currentState: EventType? {
        latestEvent?.eventType
    }

    var latestEvent: SleepWakeEvent? {
        events.max(by: { $0.timestamp < $1.timestamp })
    }

    func add(eventType: EventType, timestamp: Date) async throws {
        if shouldThrow { throw EventStoreError.consecutiveSameType }
        addCallCount += 1
        lastAddedEventType = eventType
        lastAddedTimestamp = timestamp
        let event = SleepWakeEvent(
            timestamp: timestamp,
            eventType: eventType
        )
        events.append(event)
    }

    func edit(id: UUID, newTimestamp: Date) async throws {
        if shouldThrow { throw EventStoreError.eventNotFound }
        editCallCount += 1
        if let index = events.firstIndex(where: { $0.id == id }) {
            let old = events[index]
            events[index] = SleepWakeEvent(
                id: old.id,
                timestamp: newTimestamp,
                eventType: old.eventType,
                createdAt: old.createdAt
            )
        }
    }

    func delete(id: UUID) async throws {
        if shouldThrow { throw EventStoreError.eventNotFound }
        deleteCallCount += 1
        events.removeAll { $0.id == id }
    }

    func fetchAll() async throws {
        fetchAllCallCount += 1
    }

    func fetchForDay(_ date: Date) -> [SleepWakeEvent] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        guard let endOfDay = calendar.date(
            byAdding: .day, value: 1, to: startOfDay
        ) else { return [] }
        return events.filter {
            $0.timestamp >= startOfDay && $0.timestamp < endOfDay
        }
    }
}
