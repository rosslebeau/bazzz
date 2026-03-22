import Foundation

@MainActor
protocol NotificationServiceProtocol: AnyObject, Sendable {
    func rescheduleForStateChange(
        newState: EventType,
        stateTimestamp: Date
    ) async
    func cancelAll() async
    func requestPermission() async -> Bool
}
