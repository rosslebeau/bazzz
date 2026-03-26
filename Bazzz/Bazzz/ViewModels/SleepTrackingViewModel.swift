import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class SleepTrackingViewModel {
    private let eventStore: any EventStoreProtocol
    private let syncMonitor: any SyncMonitorProtocol
    private var lastRefreshedEvents: [SleepWakeEvent] = []
    private var cachedPeriods: [SleepWakePeriod] = []

    var isFirstLaunch: Bool {
        eventStore.events.isEmpty && syncMonitor.hasCompletedInitialFetch
    }

    var currentState: EventType? {
        eventStore.currentState
    }

    var latestEvent: SleepWakeEvent? {
        eventStore.latestEvent
    }

    var events: [SleepWakeEvent] {
        eventStore.events
    }

    var elapsedDuration: TimeInterval {
        guard let latest = latestEvent else { return 0 }
        return Date.now.timeIntervalSince(latest.timestamp)
    }

    var nextActionLabel: String {
        guard let state = currentState else { return "" }
        return state.opposite.label
    }

    private(set) var todaySummary = DaySummary(totalSleep: 0, totalWake: 0)

    var errorMessage: String?

    init(eventStore: any EventStoreProtocol, syncMonitor: any SyncMonitorProtocol) {
        self.eventStore = eventStore
        self.syncMonitor = syncMonitor
        recompute()
    }

    func recordEvent(
        type: EventType,
        timestamp: Date = .now
    ) async throws {
        do {
            try await eventStore.add(eventType: type, timestamp: timestamp)
            AppLogger.events.info("Recorded \(type.rawValue)")
            recompute()
        } catch {
            AppLogger.events.error(
                "Failed to record \(type.rawValue): \(error.localizedDescription)"
            )
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func recordToggle(timestamp: Date = .now) async throws {
        guard let state = currentState else { return }
        try await recordEvent(type: state.opposite, timestamp: timestamp)
    }

    /// Cheap refresh: recomputes periods only if events changed,
    /// then updates the summary totals for ongoing period duration.
    func refreshTotals() {
        let currentEvents = eventStore.events
        if currentEvents != lastRefreshedEvents {
            recompute()
        } else {
            todaySummary = TimeCalculationService.dailyTotals(
                periods: cachedPeriods
            )
        }
    }

    /// Full recompute of periods and summary.
    func refresh() {
        recompute()
    }

    private func recompute() {
        let currentEvents = eventStore.events
        lastRefreshedEvents = currentEvents
        cachedPeriods = TimeCalculationService.computePeriodsForDay(
            events: currentEvents,
            date: .now
        )
        todaySummary = TimeCalculationService.dailyTotals(
            periods: cachedPeriods
        )
    }
}
