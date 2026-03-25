import Foundation

enum SyncPhase: Sendable {
    case idle
    case syncing
}

enum SyncResult: Sendable {
    case none
    case succeeded
    case failed(any Error)
}

@MainActor
protocol SyncMonitorProtocol: AnyObject, Observable {
    var phase: SyncPhase { get }
    var lastResult: SyncResult { get }
    var hasCompletedInitialFetch: Bool { get }

    func trackSync(_ operation: @Sendable () async throws -> Void) async
}
