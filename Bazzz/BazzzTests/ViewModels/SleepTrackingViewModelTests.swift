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
}
