import Foundation
import OSLog
import Observation

@MainActor
@Observable
final class SyncMonitor: SyncMonitorProtocol {
    private(set) var phase: SyncPhase = .idle
    private(set) var lastResult: SyncResult = .none
    private(set) var hasCompletedInitialFetch = false

    /// Synchronous callback fired immediately when `phase` changes.
    /// Needed because SwiftUI's observation can coalesce rapid changes,
    /// missing intermediate states like `.syncing` if the sync completes
    /// before the next view update cycle.
    var onPhaseChange: (() -> Void)?

    private var inFlightCount = 0
    private var anyFailed = false

    func trackSync(_ operation: @Sendable () async throws -> Void) async {
        inFlightCount += 1
        if inFlightCount == 1 {
            phase = .syncing
            anyFailed = false
            AppLogger.sync.notice("Sync started")
            onPhaseChange?()
        }

        let clock = ContinuousClock()
        let start = clock.now

        do {
            try await operation()
        } catch {
            anyFailed = true
            AppLogger.sync.error(
                "Sync operation failed: \(error.localizedDescription)"
            )
        }

        let duration = clock.now - start
        let ms = duration.components.seconds * 1000
            + duration.components.attoseconds / 1_000_000_000_000_000
        AppLogger.sync.notice(
            "Sync operation completed in \(ms)ms"
        )

        inFlightCount -= 1

        if inFlightCount == 0 {
            phase = .idle

            if anyFailed {
                lastResult = .failed(SyncError.syncFailed)
            } else {
                lastResult = .succeeded
            }

            if !hasCompletedInitialFetch {
                hasCompletedInitialFetch = true
            }

            AppLogger.sync.notice(
                "All sync operations complete — result: \(String(describing: self.lastResult))"
            )
            onPhaseChange?()
        }
    }
}

enum SyncError: Error, Sendable {
    case syncFailed
}
