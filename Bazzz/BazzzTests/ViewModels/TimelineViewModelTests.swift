import Foundation
import Testing
@testable import Bazzz

@MainActor
struct TimelineViewModelTests {
    private let calendar = Calendar.current

    private func makeDate(
        year: Int = 2026, month: Int = 3, day: Int = 21,
        hour: Int = 0, minute: Int = 0
    ) -> Date {
        calendar.date(from: DateComponents(
            year: year, month: month, day: day,
            hour: hour, minute: minute
        ))!
    }

    private func makeViewModel(
        events: [SleepWakeEvent] = []
    ) -> (TimelineViewModel, MockEventStore) {
        let store = MockEventStore()
        store.events = events
        let vm = TimelineViewModel(eventStore: store)
        return (vm, store)
    }

    // MARK: - Period List

    @Test func periodsForTodayWithEvents() {
        let events = [
            SleepWakeEvent(
                timestamp: makeDate(hour: 8),
                eventType: .wokeUp
            ),
            SleepWakeEvent(
                timestamp: makeDate(hour: 14),
                eventType: .wentToSleep
            ),
        ]
        let (vm, _) = makeViewModel(events: events)
        vm.loadDay(makeDate())

        #expect(!vm.periods.isEmpty)
    }

    // MARK: - Totals

    @Test func summaryShowsTotals() {
        let events = [
            SleepWakeEvent(
                timestamp: makeDate(hour: 8),
                eventType: .wokeUp
            ),
            SleepWakeEvent(
                timestamp: makeDate(hour: 10),
                eventType: .wentToSleep
            ),
        ]
        let (vm, _) = makeViewModel(events: events)
        vm.loadDay(makeDate())

        #expect(vm.summary.totalWake > 0)
    }

    // MARK: - Empty State

    @Test func emptyDayShowsNoPeriods() {
        let (vm, _) = makeViewModel()
        vm.loadDay(makeDate())

        #expect(vm.periods.isEmpty)
        #expect(vm.isEmpty)
    }

    // MARK: - Date Navigation

    @Test func navigateBackward() {
        let (vm, _) = makeViewModel()
        let today = calendar.startOfDay(for: .now)
        vm.loadDay(today)

        vm.navigateBackward()

        let expected = calendar.date(
            byAdding: .day, value: -1, to: today
        )!
        #expect(calendar.isDate(vm.selectedDate, inSameDayAs: expected))
    }

    @Test func navigateForward() {
        let (vm, _) = makeViewModel()
        let yesterday = calendar.date(
            byAdding: .day, value: -1, to: calendar.startOfDay(for: .now)
        )!
        vm.loadDay(yesterday)

        vm.navigateForward()

        let today = calendar.startOfDay(for: .now)
        #expect(calendar.isDate(vm.selectedDate, inSameDayAs: today))
    }

    @Test func cannotNavigatePastToday() {
        let (vm, _) = makeViewModel()
        let today = calendar.startOfDay(for: .now)
        vm.loadDay(today)

        vm.navigateForward()

        #expect(calendar.isDate(vm.selectedDate, inSameDayAs: today))
    }

    @Test func jumpToDate() {
        let (vm, _) = makeViewModel()
        let target = makeDate(day: 15)
        vm.jumpToDate(target)

        #expect(calendar.isDate(vm.selectedDate, inSameDayAs: target))
    }
}
