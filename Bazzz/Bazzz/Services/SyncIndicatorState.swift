import Foundation
import Observation

@MainActor
@Observable
final class SyncIndicatorState {
    enum DisplayMode: Sendable {
        case hidden
        case syncing
        case failed
    }

    private(set) var isVisible = false
    private(set) var displayMode: DisplayMode = .hidden

    private let syncMonitor: any SyncMonitorProtocol
    private let minimumDisplayDuration: Duration
    private let failureDismissDuration: Duration
    private var showTime: ContinuousClock.Instant?
    private var hideTask: Task<Void, Never>?

    init(
        syncMonitor: any SyncMonitorProtocol,
        minimumDisplayDuration: Duration = .seconds(1.0),
        failureDismissDuration: Duration = .seconds(2.5)
    ) {
        self.syncMonitor = syncMonitor
        self.minimumDisplayDuration = minimumDisplayDuration
        self.failureDismissDuration = failureDismissDuration
    }

    func update() {
        let currentPhase = syncMonitor.phase

        switch currentPhase {
        case .syncing:
            hideTask?.cancel()
            hideTask = nil
            show(mode: .syncing)
        case .idle:
            guard isVisible else { return }
            if case .failed = syncMonitor.lastResult {
                transitionToFailure()
            } else {
                scheduleHide()
            }
        }
    }

    private func transitionToFailure() {
        hideTask?.cancel()
        displayMode = .failed
        hideTask = Task { [weak self] in
            guard let duration = self?.failureDismissDuration else { return }
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }

    private func show(mode: DisplayMode) {
        if !isVisible {
            showTime = ContinuousClock.now
        }
        isVisible = true
        displayMode = mode
    }

    private func scheduleHide() {
        hideTask?.cancel()

        guard let showTime else {
            hide()
            return
        }

        let elapsed = ContinuousClock.now - showTime
        let remaining = minimumDisplayDuration - elapsed

        if remaining <= .zero {
            hide()
        } else {
            hideTask = Task { [weak self] in
                try? await Task.sleep(for: remaining)
                guard !Task.isCancelled else { return }
                self?.hide()
            }
        }
    }

    private func hide() {
        isVisible = false
        displayMode = .hidden
        showTime = nil
        hideTask = nil
    }
}
