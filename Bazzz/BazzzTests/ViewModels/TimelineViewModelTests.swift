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
        vm.loadToday()

        vm.navigateBackward()

        let expected = calendar.date(
            byAdding: .day, value: -1, to: calendar.startOfDay(for: .now)
        )!
        #expect(calendar.isDate(vm.selectedDate, inSameDayAs: expected))
        #expect(vm.dateSelection == .specific(expected))
    }

    @Test func navigateForwardBackToToday() {
        let (vm, _) = makeViewModel()
        let yesterday = calendar.date(
            byAdding: .day, value: -1, to: calendar.startOfDay(for: .now)
        )!
        vm.loadDay(yesterday)
        #expect(vm.dateSelection == .specific(yesterday))

        vm.navigateForward()

        #expect(vm.dateSelection == .today)
        #expect(vm.isToday)
    }

    @Test func cannotNavigatePastToday() {
        let (vm, _) = makeViewModel()
        vm.loadToday()

        vm.navigateForward()

        #expect(vm.dateSelection == .today)
    }

    @Test func jumpToDate() {
        let (vm, _) = makeViewModel()
        let target = makeDate(day: 15)
        vm.jumpToDate(target)

        #expect(calendar.isDate(vm.selectedDate, inSameDayAs: target))
        #expect(vm.dateSelection == .specific(calendar.startOfDay(for: target)))
    }

    @Test func jumpToTodaySetsDateSelectionToday() {
        let (vm, _) = makeViewModel()
        vm.jumpToDate(.now)

        #expect(vm.dateSelection == .today)
    }

    @Test func loadDayWithTodaySetsTodaySelection() {
        let (vm, _) = makeViewModel()
        vm.loadDay(.now)

        #expect(vm.dateSelection == .today)
        #expect(vm.isToday)
    }

    // MARK: - DateSelection Semantics

    @Test func todaySelectionAlwaysResolvesToCurrentDay() {
        let (vm, _) = makeViewModel()
        vm.loadToday()

        // .today resolves to current day dynamically — no stale date
        #expect(vm.dateSelection == .today)
        let resolved = vm.selectedDate
        #expect(calendar.isDateInToday(resolved))
    }

    @Test func specificSelectionIsFixed() {
        let (vm, _) = makeViewModel()
        let specificDate = makeDate(day: 15)
        vm.loadDay(specificDate)

        #expect(vm.dateSelection == .specific(calendar.startOfDay(for: specificDate)))
        #expect(!vm.isToday)
        #expect(vm.canNavigateForward)
    }

    // MARK: - Date Title

    @Test func dateTitleShowsTodayForCurrentDate() {
        let (vm, _) = makeViewModel()
        vm.loadDay(.now)

        #expect(vm.dateTitle == "Today")
    }

    @Test func dateTitleShowsYesterdayForPriorDate() {
        let (vm, _) = makeViewModel()
        let yesterday = calendar.date(
            byAdding: .day, value: -1, to: calendar.startOfDay(for: .now)
        )!
        vm.loadDay(yesterday)

        #expect(vm.dateTitle == "Yesterday")
    }

    @Test func dateTitleShowsFormattedDateForOlderDates() {
        let (vm, _) = makeViewModel()
        let oldDate = makeDate(year: 2026, month: 1, day: 5)
        vm.loadDay(oldDate)

        // Should not be "Today" or "Yesterday"
        #expect(vm.dateTitle != "Today")
        #expect(vm.dateTitle != "Yesterday")
        #expect(!vm.dateTitle.isEmpty)
    }

    // MARK: - Error Handling

    @Test func editEventErrorSetsErrorMessage() async {
        let (vm, store) = makeViewModel()
        store.shouldThrow = true

        await vm.editEventTimestamp(
            eventID: UUID(),
            newTimestamp: .now
        )

        #expect(vm.errorMessage != nil)
    }

    @Test func deleteEventErrorSetsErrorMessage() async {
        let (vm, store) = makeViewModel()
        store.shouldThrow = true

        await vm.deleteEvent(eventID: UUID())

        #expect(vm.errorMessage != nil)
    }
}
