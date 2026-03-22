import Foundation

@MainActor
protocol EventStoreProtocol: AnyObject, Observable {
    var events: [SleepWakeEvent] { get }
    var currentState: EventType? { get }
    var latestEvent: SleepWakeEvent? { get }

    func add(eventType: EventType, timestamp: Date) async throws
    func edit(id: UUID, newTimestamp: Date) async throws
    func delete(id: UUID) async throws
    func fetchAll() async throws
    func fetchForDay(_ date: Date) -> [SleepWakeEvent]
}
