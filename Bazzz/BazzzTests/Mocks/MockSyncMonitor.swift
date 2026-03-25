import Foundation
import Observation
@testable import Bazzz

@MainActor
@Observable
final class MockSyncMonitor: SyncMonitorProtocol {
    var phase: SyncPhase = .idle
    var lastResult: SyncResult = .none
    var hasCompletedInitialFetch = false
    var trackSyncCallCount = 0

    func trackSync(_ operation: @Sendable () async throws -> Void) async {
        trackSyncCallCount += 1
        try? await operation()
    }
}
