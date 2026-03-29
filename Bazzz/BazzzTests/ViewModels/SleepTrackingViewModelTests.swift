import Foundation
import Testing
@testable import Bazzz

@MainActor
struct SleepTrackingViewModelTests {
    private func makeViewModel() -> (SleepTrackingViewModel, MockEventStore, MockSyncMonitor) {
        let store = MockEventStore()
        let monitor = MockSyncMonitor()
        let vm = SleepTrackingViewModel(eventStore: store, syncMonitor: monitor)
        return (vm, store, monitor)
    }

    // MARK: - Current State

    @Test func noEventsShowsNilState() {
        let (vm, _, _) = makeViewModel()
        #expect(vm.currentState == nil)
        // Before initial fetch completes, isFirstLaunch is false (still loading)
        #expect(vm.isFirstLaunch == false)
    }

    @Test func noEventsAfterFetchShowsFirstLaunch() {
        let (vm, _, monitor) = makeViewModel()
        monitor.hasCompletedInitialFetch = true
        #expect(vm.isFirstLaunch == true)
    }

    @Test func currentStateReflectsLatestEvent() async throws {
        let (vm, store, monitor) = makeViewModel()
        monitor.hasCompletedInitialFetch = true
        store.events = [
            SleepWakeEvent(
                timestamp: Date(timeIntervalSince1970: 1000),
                eventType: .wentToSleep
            ),
        ]
        vm.refresh()
        #expect(vm.currentState == .wentToSleep)
        #expect(vm.isFirstLaunch == false)
    }

    // MARK: - Record Event

    @Test func recordEventCallsStore() async throws {
        let (vm, store, _) = makeViewModel()

        try await vm.recordEvent(type: .wentToSleep)

        #expect(store.addCallCount == 1)
        #expect(store.lastAddedEventType == .wentToSleep)
    }

    @Test func recordEventWithCustomTimestamp() async throws {
        let (vm, store, _) = makeViewModel()
        let customTime = Date(timeIntervalSince1970: 5000)

        try await vm.recordEvent(type: .wokeUp, timestamp: customTime)

        #expect(store.lastAddedTimestamp == customTime)
    }

    @Test func recordToggleUsesOppositeState() async throws {
        let (vm, store, _) = makeViewModel()
        store.events = [
            SleepWakeEvent(
                timestamp: Date(timeIntervalSince1970: 1000),
                eventType: .wentToSleep
            ),
        ]
        vm.refresh()

        try await vm.recordToggle()

        #expect(store.lastAddedEventType == .wokeUp)
    }

    // MARK: - Elapsed Duration

    @Test func elapsedDurationComputesFromLatestEvent() {
        let (vm, store, _) = makeViewModel()
        let fiveMinutesAgo = Date.now.addingTimeInterval(-300)
        store.events = [
            SleepWakeEvent(
                timestamp: fiveMinutesAgo,
                eventType: .wentToSleep
            ),
        ]
        vm.refresh()

        let elapsed = vm.elapsedDuration
        #expect(elapsed >= 299 && elapsed <= 301)
    }

    // MARK: - Error Handling

    @Test func recordEventErrorSetsErrorMessage() async {
        let (vm, store, _) = makeViewModel()
        store.shouldThrow = true

        do {
            try await vm.recordEvent(type: .wentToSleep)
        } catch {
            // Expected
        }

        #expect(vm.errorMessage != nil)
    }

    // MARK: - Refresh Totals

    @Test func refreshTotalsRecomputesWhenEventsChange() {
        let (vm, store, _) = makeViewModel()
        let twoHoursAgo = Date.now.addingTimeInterval(-7200)

        store.events = [
            SleepWakeEvent(
                timestamp: twoHoursAgo,
                eventType: .wentToSleep
            ),
        ]
        vm.refreshTotals()

        #expect(vm.todaySummary.totalSleep > 0)
    }

    @Test func refreshTotalsUseCachedPeriodsWhenEventsUnchanged() {
        let (vm, store, _) = makeViewModel()
        let twoHoursAgo = Date.now.addingTimeInterval(-7200)

        store.events = [
            SleepWakeEvent(
                timestamp: twoHoursAgo,
                eventType: .wentToSleep
            ),
        ]
        vm.refreshTotals()
        let firstSummary = vm.todaySummary

        // Call again without changing events — should still produce valid totals
        vm.refreshTotals()
        let secondSummary = vm.todaySummary

        // Both should have sleep > 0 (cached periods reused)
        #expect(firstSummary.totalSleep > 0)
        #expect(secondSummary.totalSleep > 0)
    }
}
