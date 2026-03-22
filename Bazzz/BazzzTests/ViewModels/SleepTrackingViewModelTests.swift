import Foundation
import Testing
@testable import Bazzz

@MainActor
struct SleepTrackingViewModelTests {
    private func makeViewModel() -> (SleepTrackingViewModel, MockEventStore) {
        let store = MockEventStore()
        let vm = SleepTrackingViewModel(eventStore: store)
        return (vm, store)
    }

    // MARK: - Current State

    @Test func noEventsShowsNilState() {
        let (vm, _) = makeViewModel()
        #expect(vm.currentState == nil)
        #expect(vm.isFirstLaunch == true)
    }

    @Test func currentStateReflectsLatestEvent() async throws {
        let (vm, store) = makeViewModel()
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
        let (vm, store) = makeViewModel()

        try await vm.recordEvent(type: .wentToSleep)

        #expect(store.addCallCount == 1)
        #expect(store.lastAddedEventType == .wentToSleep)
    }

    @Test func recordEventWithCustomTimestamp() async throws {
        let (vm, store) = makeViewModel()
        let customTime = Date(timeIntervalSince1970: 5000)

        try await vm.recordEvent(type: .wokeUp, timestamp: customTime)

        #expect(store.lastAddedTimestamp == customTime)
    }

    @Test func recordToggleUsesOppositeState() async throws {
        let (vm, store) = makeViewModel()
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

    // MARK: - Edit

    @Test func editEventCallsStore() async throws {
        let (vm, store) = makeViewModel()
        let event = SleepWakeEvent(
            timestamp: .now,
            eventType: .wentToSleep
        )
        store.events = [event]

        let newTime = Date(timeIntervalSince1970: 999)
        try await vm.editTimestamp(eventID: event.id, newTimestamp: newTime)

        #expect(store.editCallCount == 1)
    }

    // MARK: - Delete

    @Test func deleteEventCallsStore() async throws {
        let (vm, store) = makeViewModel()
        let event = SleepWakeEvent(
            timestamp: .now,
            eventType: .wentToSleep
        )
        store.events = [event]

        try await vm.deleteEvent(id: event.id)

        #expect(store.deleteCallCount == 1)
        #expect(store.events.isEmpty)
    }

    // MARK: - Elapsed Duration

    @Test func elapsedDurationComputesFromLatestEvent() {
        let (vm, store) = makeViewModel()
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
