import Foundation
import Testing
@testable import Bazzz

@MainActor
struct SyncIndicatorStateTests {
    private func makeState(
        minimumDisplayDuration: Duration = .seconds(1),
        failureDismissDuration: Duration = .seconds(2.5)
    ) -> (SyncIndicatorState, MockSyncMonitor) {
        let monitor = MockSyncMonitor()
        let state = SyncIndicatorState(
            syncMonitor: monitor,
            minimumDisplayDuration: minimumDisplayDuration,
            failureDismissDuration: failureDismissDuration
        )
        return (state, monitor)
    }

    // MARK: - Initial State

    @Test func initiallyHidden() {
        let (state, _) = makeState()

        #expect(state.isVisible == false)
        #expect(state.displayMode == .hidden)
    }

    // MARK: - Show on Syncing

    @Test func showsWhenPhaseIsSyncing() {
        let (state, monitor) = makeState()

        monitor.phase = .syncing
        state.update()

        #expect(state.isVisible == true)
        #expect(state.displayMode == .syncing)
    }

    // MARK: - Minimum Display Duration

    @Test func staysVisibleForMinimumDurationWhenSyncCompletesInstantly() async {
        let (state, monitor) = makeState(
            minimumDisplayDuration: .milliseconds(200)
        )

        monitor.phase = .syncing
        state.update()
        #expect(state.isVisible == true)

        // Sync completes instantly
        monitor.phase = .idle
        monitor.lastResult = .succeeded
        state.update()

        // Should still be visible — minimum duration not elapsed
        #expect(state.isVisible == true)

        // Wait for minimum duration to elapse
        try? await Task.sleep(for: .milliseconds(300))

        #expect(state.isVisible == false)
        #expect(state.displayMode == .hidden)
    }

    @Test func hidesImmediatelyWhenMinimumDurationAlreadyElapsed() async {
        let (state, monitor) = makeState(
            minimumDisplayDuration: .milliseconds(50)
        )

        monitor.phase = .syncing
        state.update()

        // Wait longer than minimum duration
        try? await Task.sleep(for: .milliseconds(100))

        // Sync completes after minimum has passed
        monitor.phase = .idle
        monitor.lastResult = .succeeded
        state.update()

        // Should hide immediately (or very quickly)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(state.isVisible == false)
    }

    @Test func staysVisibleForFullSyncDurationWhenSyncExceedsMinimum() async {
        let (state, monitor) = makeState(
            minimumDisplayDuration: .milliseconds(50)
        )

        monitor.phase = .syncing
        state.update()
        #expect(state.isVisible == true)

        // Sync takes longer than minimum
        try? await Task.sleep(for: .milliseconds(100))

        // Still syncing — should still be visible
        #expect(state.isVisible == true)
        #expect(state.displayMode == .syncing)
    }

    // MARK: - New Sync Cancels Scheduled Hide

    @Test func newSyncCancelsPendingHide() async {
        let (state, monitor) = makeState(
            minimumDisplayDuration: .milliseconds(200)
        )

        // First sync starts and completes quickly
        monitor.phase = .syncing
        state.update()
        monitor.phase = .idle
        monitor.lastResult = .succeeded
        state.update()

        // Hide is scheduled but hasn't fired yet
        #expect(state.isVisible == true)

        // New sync starts — should cancel pending hide
        monitor.phase = .syncing
        state.update()

        // Wait past the original hide time
        try? await Task.sleep(for: .milliseconds(300))

        // Should still be visible because new sync is active
        #expect(state.isVisible == true)
        #expect(state.displayMode == .syncing)
    }

    // MARK: - Failure Display

    @Test func showsFailureModeOnSyncFailure() {
        let (state, monitor) = makeState()

        monitor.phase = .syncing
        state.update()

        monitor.phase = .idle
        monitor.lastResult = .failed(SyncError.syncFailed)
        state.update()

        #expect(state.isVisible == true)
        #expect(state.displayMode == .failed)
    }

    @Test func failureAutoDismissesAfterDuration() async {
        let (state, monitor) = makeState(
            failureDismissDuration: .milliseconds(200)
        )

        monitor.phase = .syncing
        state.update()

        monitor.phase = .idle
        monitor.lastResult = .failed(SyncError.syncFailed)
        state.update()

        #expect(state.displayMode == .failed)
        #expect(state.isVisible == true)

        // Wait for failure dismiss duration
        try? await Task.sleep(for: .milliseconds(300))

        #expect(state.isVisible == false)
        #expect(state.displayMode == .hidden)
    }

    @Test func failureClearsWhenNextSyncSucceeds() async {
        let (state, monitor) = makeState(
            minimumDisplayDuration: .milliseconds(200),
            failureDismissDuration: .milliseconds(500)
        )

        // Fail
        monitor.phase = .syncing
        state.update()
        monitor.phase = .idle
        monitor.lastResult = .failed(SyncError.syncFailed)
        state.update()
        #expect(state.displayMode == .failed)

        // New sync starts before auto-dismiss
        monitor.phase = .syncing
        state.update()
        #expect(state.displayMode == .syncing)

        // Succeeds
        monitor.phase = .idle
        monitor.lastResult = .succeeded
        state.update()

        // Wait for minimum display duration to elapse
        try? await Task.sleep(for: .milliseconds(300))

        #expect(state.isVisible == false)
        #expect(state.displayMode == .hidden)
    }
}
