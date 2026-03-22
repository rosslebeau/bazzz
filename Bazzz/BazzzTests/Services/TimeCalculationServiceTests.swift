import Foundation
import Testing
@testable import Bazzz

struct TimeCalculationServiceTests {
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

    // MARK: - Period Derivation

    @Test func singleSleepEventProducesOngoingPeriod() {
        let events = [
            SleepWakeEvent(
                timestamp: makeDate(hour: 22),
                eventType: .wentToSleep
            ),
        ]
        let today = makeDate()
        let periods = TimeCalculationService.computePeriodsForDay(
            events: events, date: today
        )
        #expect(periods.count == 1)
        #expect(periods.first?.eventType == .wentToSleep)
    }

    @Test func twoEventsProduceOnePeriodPlusOngoing() {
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
        let today = makeDate()
        let periods = TimeCalculationService.computePeriodsForDay(
            events: events, date: today
        )
        #expect(periods.count == 2)
        #expect(periods[0].eventType == .wokeUp)
        #expect(periods[1].eventType == .wentToSleep)
    }

    // MARK: - Duration Calculation

    @Test func durationCalculation() {
        let events = [
            SleepWakeEvent(
                timestamp: makeDate(hour: 8),
                eventType: .wokeUp
            ),
            SleepWakeEvent(
                timestamp: makeDate(hour: 10, minute: 30),
                eventType: .wentToSleep
            ),
        ]
        let today = makeDate()
        let periods = TimeCalculationService.computePeriodsForDay(
            events: events, date: today
        )
        let wakePeriod = periods.first { $0.eventType == .wokeUp }
        #expect(wakePeriod != nil)
        // 2.5 hours = 9000 seconds
        let duration = wakePeriod?.duration ?? 0
        #expect(abs(duration - 9000) < 1)
    }

    // MARK: - Daily Totals

    @Test func dailyTotalsSum() {
        let periods = [
            SleepWakePeriod(
                id: UUID().uuidString,
                sourceEventID: nil,
                eventType: .wokeUp,
                start: makeDate(hour: 8),
                end: makeDate(hour: 10),
                isOngoing: false
            ),
            SleepWakePeriod(
                id: UUID().uuidString,
                sourceEventID: nil,
                eventType: .wentToSleep,
                start: makeDate(hour: 10),
                end: makeDate(hour: 12),
                isOngoing: false
            ),
            SleepWakePeriod(
                id: UUID().uuidString,
                sourceEventID: nil,
                eventType: .wokeUp,
                start: makeDate(hour: 12),
                end: makeDate(hour: 15),
                isOngoing: false
            ),
        ]
        let summary = TimeCalculationService.dailyTotals(periods: periods)
        // Wake: 2h + 3h = 5h = 18000s
        #expect(abs(summary.totalWake - 18000) < 1)
        // Sleep: 2h = 7200s
        #expect(abs(summary.totalSleep - 7200) < 1)
    }

    // MARK: - Empty Day

    @Test func emptyDayReturnsNoPeriods() {
        let periods = TimeCalculationService.computePeriodsForDay(
            events: [], date: makeDate()
        )
        #expect(periods.isEmpty)
    }

    // MARK: - Midnight-Spanning Period

    @Test func midnightSpanningPeriodSplits() {
        let events = [
            SleepWakeEvent(
                timestamp: makeDate(day: 20, hour: 22),
                eventType: .wentToSleep
            ),
            SleepWakeEvent(
                timestamp: makeDate(day: 21, hour: 7),
                eventType: .wokeUp
            ),
        ]
        // Day 21 should show the sleep period from midnight to 7am
        let day21 = makeDate(day: 21)
        let periods = TimeCalculationService.computePeriodsForDay(
            events: events, date: day21
        )
        #expect(periods.count == 2)
        // First period: sleep from midnight to 7am
        let sleepPeriod = periods.first {
            $0.eventType == .wentToSleep
        }
        #expect(sleepPeriod != nil)
        // 7 hours = 25200 seconds
        if let sleep = sleepPeriod {
            #expect(abs(sleep.duration - 25200) < 1)
        }
    }

    // MARK: - Format Duration

    @Test func formatDuration() {
        #expect(SleepWakePeriod.formatDuration(3600) == "1h 0m")
        #expect(SleepWakePeriod.formatDuration(5400) == "1h 30m")
        #expect(SleepWakePeriod.formatDuration(300) == "5m")
        #expect(SleepWakePeriod.formatDuration(0) == "0m")
    }
}
