import Combine
import SwiftUI

struct SleepTrackingView: View {
    @Bindable var viewModel: SleepTrackingViewModel
    let syncState: SyncIndicatorState

    @State private var now = Date.now
    private let timer = Timer.publish(
        every: 1,
        on: .main,
        in: .common
    ).autoconnect()

    var body: some View {
        Group {
            if viewModel.events.isEmpty && !viewModel.isFirstLaunch {
                Color.clear
            } else if viewModel.isFirstLaunch {
                firstLaunchView
            } else {
                trackingView
            }
        }
        .onReceive(timer) { _ in
            now = .now
            viewModel.refreshTotals()
        }
        .alert(
            "Error",
            isPresented: .init(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )
        ) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - First Launch

    private var firstLaunchView: some View {
        VStack(spacing: 32) {
            Text("What is Baz doing right now?")
                .font(.title2)
                .fontWeight(.semibold)

            VStack(spacing: 16) {
                stateButton(
                    label: "Went to Sleep",
                    icon: "moon.fill",
                    type: .wentToSleep
                )
                stateButton(
                    label: "Woke Up",
                    icon: "sun.max.fill",
                    type: .wokeUp
                )
            }
            .padding(.horizontal)
        }
        .padding()
    }

    // MARK: - Tracking

    private var trackingView: some View {
        VStack(spacing: 32) {
            Spacer()

            currentStateSection

            toggleButton

            dailyTotalsSection

            Spacer()
        }
        .padding()
    }

    // Unique phase offsets per letter for the vibration animation.
    // Each letter gets independent x/y phases so they jitter in different directions.
    private static let vibrationPhases: [(x: Double, y: Double)] = [
        (1.3, 4.7), (3.9, 0.8), (5.2, 2.6), (0.5, 5.9), (4.1, 1.4),
    ]

    private var currentStateSection: some View {
        VStack(spacing: 8) {
            if let state = viewModel.currentState {
                let isSyncing = syncState.displayMode == .syncing
                if state.isAsleep {
                    waveText("Asleep", isAnimating: isSyncing)
                } else {
                    vibrateText("Awake", isAnimating: isSyncing)
                }

                Text(elapsedText)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
        }
    }

    private func waveText(_ text: String, isAnimating: Bool) -> some View {
        SwiftUI.TimelineView(.animation(paused: !isAnimating)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 0) {
                ForEach(Array(text.enumerated()), id: \.offset) { index, character in
                    Text(String(character))
                        .offset(y: isAnimating ? sin(time * 4 + Double(index) * 0.6) * 5 : 0)
                }
            }
            .font(.largeTitle)
            .fontWeight(.bold)
            .animation(.easeOut(duration: 0.3), value: isAnimating)
        }
    }

    private func vibrateText(_ text: String, isAnimating: Bool) -> some View {
        SwiftUI.TimelineView(.animation(paused: !isAnimating)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 0) {
                ForEach(Array(text.enumerated()), id: \.offset) { index, character in
                    let phases = Self.vibrationPhases[index]
                    Text(String(character))
                        .offset(
                            x: isAnimating ? sin(time * 20 + phases.x) * 0.8 : 0,
                            y: isAnimating ? sin(time * 28 + phases.y) * 0.8 : 0
                        )
                }
            }
            .font(.largeTitle)
            .fontWeight(.bold)
            .animation(.easeOut(duration: 0.3), value: isAnimating)
        }
    }

    private var elapsedText: String {
        guard let latest = viewModel.latestEvent else { return "" }
        let elapsed = now.timeIntervalSince(latest.timestamp)
        let hours = Int(elapsed) / 3600
        let minutes = (Int(elapsed) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }

    private var toggleButton: some View {
        Button {
            Task { try? await viewModel.recordToggle() }
        } label: {
            HStack(spacing: 12) {
                Image(
                    systemName: viewModel.currentState?.isAsleep == true
                        ? "sun.max.fill" : "moon.fill"
                )
                .font(.title2)
                Text(viewModel.nextActionLabel)
                    .font(.title2)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 16))
    }

    private var dailyTotalsSection: some View {
        HStack(spacing: 40) {
            VStack(spacing: 4) {
                Image(systemName: "moon.fill")
                    .foregroundStyle(.indigo)
                Text("Sleep")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(viewModel.todaySummary.formattedSleep)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            VStack(spacing: 4) {
                Image(systemName: "sun.max.fill")
                    .foregroundStyle(.orange)
                Text("Wake")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(viewModel.todaySummary.formattedWake)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
    }

    // MARK: - Helpers

    private func stateButton(
        label: String,
        icon: String,
        type: EventType
    ) -> some View {
        Button {
            Task { try? await viewModel.recordEvent(type: type) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                Text(label)
                    .font(.title2)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 16))
    }
}
