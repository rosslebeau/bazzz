import Foundation
import Testing
@testable import Bazzz

@MainActor
struct SyncMonitorTests {
    private func makeMonitor() -> SyncMonitor {
        SyncMonitor()
    }

    // MARK: - Initial State

    @Test func initialState() {
        let monitor = makeMonitor()

        #expect(monitor.phase == .idle)
        #expect(monitor.hasCompletedInitialFetch == false)
        if case .none = monitor.lastResult {} else {
            Issue.record("Expected lastResult to be .none")
        }
    }

    // MARK: - Successful Sync

    @Test func trackSyncTransitionsToSyncingThenIdle() async {
        let monitor = makeMonitor()

        var didObserveSyncing = false

        await monitor.trackSync {
            await MainActor.run {
                if case .syncing = monitor.phase {
                    didObserveSyncing = true
                }
            }
        }

        #expect(didObserveSyncing)
        #expect(monitor.phase == .idle)
        if case .succeeded = monitor.lastResult {} else {
            Issue.record("Expected lastResult to be .succeeded")
        }
    }

    // MARK: - Failed Sync

    @Test func trackSyncRecordsFailureOnThrow() async {
        let monitor = makeMonitor()

        await monitor.trackSync {
            throw SyncError.syncFailed
        }

        #expect(monitor.phase == .idle)
        if case .failed = monitor.lastResult {} else {
            Issue.record("Expected lastResult to be .failed")
        }
    }

    // MARK: - hasCompletedInitialFetch

    @Test func hasCompletedInitialFetchSetOnFirstCompletion() async {
        let monitor = makeMonitor()
        #expect(monitor.hasCompletedInitialFetch == false)

        await monitor.trackSync {}

        #expect(monitor.hasCompletedInitialFetch == true)
    }

    @Test func hasCompletedInitialFetchSetEvenOnFailure() async {
        let monitor = makeMonitor()

        await monitor.trackSync {
            throw SyncError.syncFailed
        }

        #expect(monitor.hasCompletedInitialFetch == true)
    }

    @Test func hasCompletedInitialFetchNeverResetsToFalse() async {
        let monitor = makeMonitor()

        await monitor.trackSync {}
        #expect(monitor.hasCompletedInitialFetch == true)

        await monitor.trackSync {
            throw SyncError.syncFailed
        }
        #expect(monitor.hasCompletedInitialFetch == true)
    }

    // MARK: - Concurrent Tracking

    @Test func concurrentSyncsKeepPhaseSyncingUntilAllComplete() async {
        let monitor = makeMonitor()

        // Use continuations to control when each sync completes
        var resumeFirst: CheckedContinuation<Void, any Error>?
        var resumeSecond: CheckedContinuation<Void, any Error>?

        let firstTask = Task {
            await monitor.trackSync {
                try await withCheckedThrowingContinuation { continuation in
                    resumeFirst = continuation
                }
            }
        }

        // Yield to let firstTask start and reach the continuation
        try? await Task.sleep(for: .milliseconds(50))

        #expect(monitor.phase == .syncing)

        let secondTask = Task {
            await monitor.trackSync {
                try await withCheckedThrowingContinuation { continuation in
                    resumeSecond = continuation
                }
            }
        }

        // Yield to let secondTask start
        try? await Task.sleep(for: .milliseconds(50))

        #expect(monitor.phase == .syncing)

        // Complete first, second still running
        resumeFirst?.resume()
        await firstTask.value

        #expect(monitor.phase == .syncing)

        // Complete second
        resumeSecond?.resume()
        await secondTask.value

        #expect(monitor.phase == .idle)
    }

    // MARK: - Recovery After Failure

    @Test func successfulSyncAfterFailureUpdatesResult() async {
        let monitor = makeMonitor()

        await monitor.trackSync {
            throw SyncError.syncFailed
        }

        if case .failed = monitor.lastResult {} else {
            Issue.record("Expected lastResult to be .failed")
        }

        await monitor.trackSync {}

        if case .succeeded = monitor.lastResult {} else {
            Issue.record("Expected lastResult to be .succeeded after recovery")
        }
    }
}
