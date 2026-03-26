import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class TimelineViewModel {
    private let eventStore: any EventStoreProtocol
    private let calendar = Calendar.current
    private var lastRefreshedEvents: [SleepWakeEvent] = []

    private(set) var selectedDate: Date = Calendar.current.startOfDay(
        for: .now
    )
    private(set) var periods: [SleepWakePeriod] = []
    private(set) var summary: DaySummary = DaySummary(
        totalSleep: 0,
        totalWake: 0
    )
    var errorMessage: String?

    var isEmpty: Bool { periods.isEmpty }

    var isToday: Bool {
        calendar.isDateInToday(selectedDate)
    }

    var canNavigateForward: Bool {
        !isToday
    }

    var dateTitle: String {
        if isToday {
            return "Today"
        }
        if calendar.isDateInYesterday(selectedDate) {
            return "Yesterday"
        }
        return selectedDate.formatted(date: .abbreviated, time: .omitted)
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
        selectedDate = calendar.startOfDay(for: date)
        lastRefreshedEvents = []
        recompute()
    }

    func loadToday() {
        loadDay(.now)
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
        loadDay(min(next, today))
    }

    func jumpToDate(_ date: Date) {
        let today = calendar.startOfDay(for: .now)
        let target = calendar.startOfDay(for: date)
        loadDay(min(target, today))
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
