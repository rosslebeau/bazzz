import Foundation
import OSLog

struct SleepWakePeriod: Sendable, Identifiable, Equatable {
    let id: String
    let sourceEventID: UUID?
    let eventType: EventType
    let start: Date
    let end: Date?
    let isOngoing: Bool

    var duration: TimeInterval {
        let endTime = end ?? .now
        return endTime.timeIntervalSince(start)
    }

    var formattedDuration: String {
        Self.formatDuration(duration)
    }

    static func formatDuration(_ interval: TimeInterval) -> String {
        let totalMinutes = Int(interval) / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}

struct DaySummary: Sendable {
    let totalSleep: TimeInterval
    let totalWake: TimeInterval

    var formattedSleep: String {
        SleepWakePeriod.formatDuration(totalSleep)
    }

    var formattedWake: String {
        SleepWakePeriod.formatDuration(totalWake)
    }
}

enum TimeCalculationService {
    static func computePeriodsForDay(
        events: [SleepWakeEvent],
        date: Date
    ) -> [SleepWakePeriod] {
        let start = ContinuousClock.now
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        guard let dayEnd = calendar.date(
            byAdding: .day, value: 1, to: dayStart
        ) else { return [] }

        let sorted = events.sorted()
        var periods: [SleepWakePeriod] = []

        // Find events relevant to this day
        // Include the last event before dayStart to handle spanning periods
        let allSorted = sorted
        var relevantStartIndex = allSorted.firstIndex {
            $0.timestamp >= dayStart
        } ?? allSorted.endIndex

        // Check if there's a period spanning into this day
        if relevantStartIndex > 0 {
            let preceding = allSorted[relevantStartIndex - 1]
            if preceding.timestamp < dayStart {
                // This event started a period that spans into our day
                let nextIndex = relevantStartIndex
                let periodEnd: Date?
                let isOngoing: Bool
                if nextIndex < allSorted.endIndex {
                    let next = allSorted[nextIndex]
                    if next.timestamp <= dayEnd {
                        periodEnd = next.timestamp
                        isOngoing = false
                    } else {
                        periodEnd = dayEnd
                        isOngoing = calendar.isDateInToday(date)
                    }
                } else {
                    periodEnd = nil
                    isOngoing = true
                }
                periods.append(SleepWakePeriod(
                    id: "\(preceding.id)-\(dayStart.timeIntervalSince1970)",
                    sourceEventID: preceding.id,
                    eventType: preceding.eventType,
                    start: dayStart,
                    end: periodEnd,
                    isOngoing: isOngoing
                ))
            }
        }

        // Process events within the day
        for i in relevantStartIndex..<allSorted.endIndex {
            let event = allSorted[i]
            guard event.timestamp < dayEnd else { break }

            let nextIndex = i + 1
            if nextIndex < allSorted.endIndex {
                let next = allSorted[nextIndex]
                let clampedEnd = min(next.timestamp, dayEnd)
                periods.append(SleepWakePeriod(
                    id: "\(event.id)-\(event.timestamp.timeIntervalSince1970)",
                    sourceEventID: event.id,
                    eventType: event.eventType,
                    start: event.timestamp,
                    end: clampedEnd,
                    isOngoing: false
                ))
            } else {
                // Last event — ongoing period
                periods.append(SleepWakePeriod(
                    id: "\(event.id)-\(event.timestamp.timeIntervalSince1970)",
                    sourceEventID: event.id,
                    eventType: event.eventType,
                    start: event.timestamp,
                    end: calendar.isDateInToday(date) ? nil : dayEnd,
                    isOngoing: calendar.isDateInToday(date)
                ))
            }
        }

        let duration = ContinuousClock.now - start
        AppLogger.timeline.debug(
            "Computed \(periods.count) periods for \(date.formatted(date: .abbreviated, time: .omitted)) in \(duration)"
        )
        return periods
    }

    static func dailyTotals(
        periods: [SleepWakePeriod]
    ) -> DaySummary {
        var totalSleep: TimeInterval = 0
        var totalWake: TimeInterval = 0
        for period in periods {
            if period.eventType.isAsleep {
                totalSleep += period.duration
            } else {
                totalWake += period.duration
            }
        }
        return DaySummary(totalSleep: totalSleep, totalWake: totalWake)
    }
}
