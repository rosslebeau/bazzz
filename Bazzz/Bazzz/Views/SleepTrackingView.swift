import Combine
import SwiftUI

struct SleepTrackingView: View {
    @Bindable var viewModel: SleepTrackingViewModel
    @State private var showTimestampAdjustment = false
    @State private var adjustedTimestamp = Date.now
    @State private var pendingEventType: EventType?
    @State private var showDeleteConfirmation = false
    @State private var eventToDelete: SleepWakeEvent?
    @State private var editingEvent: SleepWakeEvent?
    @State private var editTimestamp = Date.now
    @State private var showEditSheet = false

    // Live elapsed timer
    @State private var now = Date.now
    private let timer = Timer.publish(
        every: 1,
        on: .main,
        in: .common
    ).autoconnect()

    var body: some View {
        Group {
            if viewModel.isFirstLaunch {
                firstLaunchView
            } else {
                trackingView
            }
        }
        .onReceive(timer) { _ in
            now = .now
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
                Button {
                    Task {
                        try? await viewModel.recordEvent(type: .wentToSleep)
                    }
                } label: {
                    Label("Went to Sleep", systemImage: "moon.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button {
                    Task {
                        try? await viewModel.recordEvent(type: .wokeUp)
                    }
                } label: {
                    Label("Woke Up", systemImage: "sun.max.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(.horizontal)
        }
        .padding()
    }

    // MARK: - Tracking

    private var trackingView: some View {
        VStack(spacing: 24) {
            currentStateSection
            toggleActionSection
            recentEventsSection
        }
        .padding()
        .sheet(isPresented: $showTimestampAdjustment) {
            timestampAdjustmentSheet
        }
        .sheet(isPresented: $showEditSheet) {
            editTimestampSheet
        }
        .confirmationDialog(
            "Delete Event",
            isPresented: $showDeleteConfirmation,
            presenting: eventToDelete
        ) { event in
            Button("Delete", role: .destructive) {
                Task { try? await viewModel.deleteEvent(id: event.id) }
            }
        } message: { event in
            Text(
                "Delete \(event.eventType.label) at \(event.timestamp.formatted(date: .omitted, time: .shortened))?"
            )
        }
    }

    private var currentStateSection: some View {
        VStack(spacing: 8) {
            if let state = viewModel.currentState {
                Text(state.isAsleep ? "Asleep" : "Awake")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text(elapsedText)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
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

    private var toggleActionSection: some View {
        VStack(spacing: 12) {
            Button {
                Task { try? await viewModel.recordToggle() }
            } label: {
                Text(viewModel.nextActionLabel)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Button("Adjust time...") {
                adjustedTimestamp = .now
                pendingEventType = viewModel.currentState?.opposite
                showTimestampAdjustment = true
            }
            .font(.footnote)
        }
    }

    private var recentEventsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recent Events")
                .font(.headline)

            ForEach(viewModel.events.suffix(10).reversed()) { event in
                HStack {
                    Image(
                        systemName: event.eventType.isAsleep
                            ? "moon.fill" : "sun.max.fill"
                    )
                    Text(event.eventType.label)
                    Spacer()
                    Text(
                        event.timestamp.formatted(
                            date: .abbreviated,
                            time: .shortened
                        )
                    )
                    .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
                .contextMenu {
                    Button("Edit Time") {
                        editingEvent = event
                        editTimestamp = event.timestamp
                        showEditSheet = true
                    }
                    Button("Delete", role: .destructive) {
                        eventToDelete = event
                        showDeleteConfirmation = true
                    }
                }
            }
        }
    }

    // MARK: - Sheets

    private var timestampAdjustmentSheet: some View {
        NavigationStack {
            Form {
                DatePicker(
                    "Time",
                    selection: $adjustedTimestamp,
                    in: ...Date.now
                )
            }
            .navigationTitle("Adjust Time")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showTimestampAdjustment = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let type = pendingEventType {
                            Task {
                                try? await viewModel.recordEvent(
                                    type: type,
                                    timestamp: adjustedTimestamp
                                )
                            }
                        }
                        showTimestampAdjustment = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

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
                        if let event = editingEvent {
                            Task {
                                try? await viewModel.editTimestamp(
                                    eventID: event.id,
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
}
