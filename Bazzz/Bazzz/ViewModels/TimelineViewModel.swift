import Foundation
import Observation
import OSLog

enum DateSelection: Equatable, Sendable {
    case today
    case specific(Date)

    var resolvedDate: Date {
        switch self {
        case .today:
            Calendar.current.startOfDay(for: .now)
        case .specific(let date):
            date
        }
    }

    var isToday: Bool {
        switch self {
        case .today:
            true
        case .specific:
            false
        }
    }
}

@MainActor
@Observable
final class TimelineViewModel {
    private let eventStore: any EventStoreProtocol
    private let calendar = Calendar.current
    private var lastRefreshedEvents: [SleepWakeEvent] = []

    private(set) var dateSelection: DateSelection = .today
    private(set) var periods: [SleepWakePeriod] = []
    private(set) var summary: DaySummary = DaySummary(
        totalSleep: 0,
        totalWake: 0
    )
    var errorMessage: String?

    var selectedDate: Date { dateSelection.resolvedDate }

    var isEmpty: Bool { periods.isEmpty }

    var isToday: Bool { dateSelection.isToday }

    var canNavigateForward: Bool { !isToday }

    var dateTitle: String {
        if isToday {
            return "Today"
        }
        let date = selectedDate
        if calendar.isDateInYesterday(date) {
            return "Yesterday"
        }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    init(eventStore: any EventStoreProtocol) {
        self.eventStore = eventStore
        observeEventChanges()
    }

    private func observeEventChanges() {
        withObservationTracking {
            _ = eventStore.events
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.refresh()
                self.observeEventChanges()
            }
        }
    }

    func loadDay(_ date: Date) {
        let startOfDay = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: .now)
        if startOfDay == today {
            dateSelection = .today
        } else {
            dateSelection = .specific(startOfDay)
        }
        lastRefreshedEvents = []
        recompute()
    }

    func loadToday() {
        dateSelection = .today
        lastRefreshedEvents = []
        recompute()
    }

    func navigateBackward() {
        guard let previous = calendar.date(
            byAdding: .day, value: -1, to: selectedDate
        ) else { return }
        loadDay(previous)
    }

    func navigateForward() {
        guard canNavigateForward else { return }
        guard let next = calendar.date(
            byAdding: .day, value: 1, to: selectedDate
        ) else { return }
        let today = calendar.startOfDay(for: .now)
        if next >= today {
            loadToday()
        } else {
            loadDay(next)
        }
    }

    func jumpToDate(_ date: Date) {
        let today = calendar.startOfDay(for: .now)
        let target = calendar.startOfDay(for: date)
        if target >= today {
            loadToday()
        } else {
            loadDay(target)
        }
    }

    func editEventTimestamp(eventID: UUID, newTimestamp: Date) async {
        do {
            try await eventStore.edit(id: eventID, newTimestamp: newTimestamp)
            recompute()
        } catch {
            AppLogger.events.error(
                "Failed to edit event \(eventID): \(error.localizedDescription)"
            )
            errorMessage = error.localizedDescription
        }
    }

    func deleteEvent(eventID: UUID) async {
        do {
            try await eventStore.delete(id: eventID)
            recompute()
        } catch {
            AppLogger.events.error(
                "Failed to delete event \(eventID): \(error.localizedDescription)"
            )
            errorMessage = error.localizedDescription
        }
    }

    /// Cheap refresh: recomputes periods only if events changed,
    /// then updates the summary totals for ongoing period duration.
    func refresh() {
        let currentEvents = eventStore.events
        if currentEvents != lastRefreshedEvents {
            recompute()
        } else if periods.contains(where: \.isOngoing) {
            summary = TimeCalculationService.dailyTotals(periods: periods)
        }
    }

    private func recompute() {
        lastRefreshedEvents = eventStore.events
        periods = TimeCalculationService.computePeriodsForDay(
            events: lastRefreshedEvents,
            date: selectedDate
        )
        summary = TimeCalculationService.dailyTotals(periods: periods)
    }
}
