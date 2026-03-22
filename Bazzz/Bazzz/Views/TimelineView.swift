import Combine
import SwiftUI

struct TimelineView: View {
    @Bindable var viewModel: TimelineViewModel

    @State private var now = Date.now
    private let timer = Timer.publish(
        every: 1,
        on: .main,
        in: .common
    ).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            DayNavigationView(viewModel: viewModel)
            Divider()
            summaryHeader
            Divider()
            if viewModel.isEmpty {
                emptyState
            } else {
                periodList
            }
        }
        .onReceive(timer) { _ in
            now = .now
            if viewModel.isToday {
                viewModel.refresh()
            }
        }
    }

    // MARK: - Summary Header

    private var summaryHeader: some View {
        HStack(spacing: 24) {
            VStack {
                Text("Sleep")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(viewModel.summary.formattedSleep)
                    .font(.title3)
                    .fontWeight(.semibold)
            }
            VStack {
                Text("Wake")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(viewModel.summary.formattedWake)
                    .font(.title3)
                    .fontWeight(.semibold)
            }
        }
        .padding()
    }

    // MARK: - Period List

    private var periodList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(viewModel.periods) { period in
                    periodRow(period)
                    Divider()
                }
            }
        }
    }

    private func periodRow(_ period: SleepWakePeriod) -> some View {
        HStack {
            Image(
                systemName: period.eventType.isAsleep
                    ? "moon.fill" : "sun.max.fill"
            )
            .foregroundStyle(
                period.eventType.isAsleep ? .indigo : .orange
            )
            .frame(width: 24)

            VStack(alignment: .leading) {
                Text(period.eventType.isAsleep ? "Asleep" : "Awake")
                    .font(.body)
                Text(timeRange(period))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(period.formattedDuration)
                .font(.body)
                .fontWeight(.medium)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    private func timeRange(_ period: SleepWakePeriod) -> String {
        let start = period.start.formatted(
            date: .omitted,
            time: .shortened
        )
        if period.isOngoing {
            return "\(start) - now"
        }
        if let end = period.end {
            let endStr = end.formatted(
                date: .omitted,
                time: .shortened
            )
            return "\(start) - \(endStr)"
        }
        return start
    }

    // MARK: - Empty State

    private var emptyState: some View {
        ContentUnavailableView(
            "No Events",
            systemImage: "moon.zzz",
            description: Text("No sleep or wake events recorded for this day.")
        )
    }
}
