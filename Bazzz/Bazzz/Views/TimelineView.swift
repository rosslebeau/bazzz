import Combine
import SwiftUI

struct TimelineView: View {
    @Bindable var viewModel: TimelineViewModel

    @State private var now = Date.now
    @State private var editingPeriod: SleepWakePeriod?
    @State private var editTimestamp = Date.now
    @State private var showEditSheet = false
    @State private var periodToDelete: SleepWakePeriod?
    @State private var showDeleteConfirmation = false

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
        .sheet(isPresented: $showEditSheet) {
            editTimestampSheet
        }
        .alert(
            "Delete Event",
            isPresented: $showDeleteConfirmation
        ) {
            Button("Delete", role: .destructive) {
                if let eventID = periodToDelete?.sourceEventID {
                    Task { await viewModel.deleteEvent(eventID: eventID) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let period = periodToDelete {
                Text(
                    "Delete \(period.eventType.isAsleep ? "sleep" : "wake") event at \(period.start.formatted(date: .omitted, time: .shortened))?"
                )
            }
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
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            VStack {
                Text("Wake")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(viewModel.summary.formattedWake)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .padding()
    }

    // MARK: - Period List

    private var periodList: some View {
        List(viewModel.periods) { period in
            periodRow(period)
                .swipeActions(edge: .trailing) {
                    if period.sourceEventID != nil {
                        Button(role: .destructive) {
                            periodToDelete = period
                            showDeleteConfirmation = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
                .swipeActions(edge: .leading) {
                    if period.sourceEventID != nil {
                        Button {
                            editingPeriod = period
                            editTimestamp = period.start
                            showEditSheet = true
                        } label: {
                            Label("Edit Time", systemImage: "pencil")
                        }
                        .tint(.blue)
                    }
                }
                .listRowInsets(EdgeInsets(
                    top: 0, leading: 0, bottom: 0, trailing: 0
                ))
        }
        .listStyle(.plain)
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

    // MARK: - Edit Sheet

    private var editTimestampSheet: some View {
        NavigationStack {
            Form {
                DatePicker(
                    "New Time",
                    selection: $editTimestamp,
                    in: ...Date.now
                )
            }
            .navigationTitle("Edit Event Time")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showEditSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let eventID = editingPeriod?.sourceEventID {
                            Task {
                                await viewModel.editEventTimestamp(
                                    eventID: eventID,
                                    newTimestamp: editTimestamp
                                )
                            }
                        }
                        showEditSheet = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Empty State

    private var emptyState: some View {
        ContentUnavailableView(
            "No Events",
            systemImage: "moon.zzz",
            description: Text(
                "No sleep or wake events recorded for this day."
            )
        )
    }
}
