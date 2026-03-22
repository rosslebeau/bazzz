import Foundation
@testable import Bazzz

@MainActor
final class MockNotificationService: NotificationServiceProtocol {
    var rescheduleCallCount = 0
    var cancelAllCallCount = 0
    var lastNewState: EventType?
    var lastStateTimestamp: Date?
    var permissionGranted = true

    func rescheduleForStateChange(
        newState: EventType,
        stateTimestamp: Date
    ) async {
        rescheduleCallCount += 1
        lastNewState = newState
        lastStateTimestamp = stateTimestamp
    }

    func cancelAll() async {
        cancelAllCallCount += 1
    }

    func requestPermission() async -> Bool {
        permissionGranted
    }
}
