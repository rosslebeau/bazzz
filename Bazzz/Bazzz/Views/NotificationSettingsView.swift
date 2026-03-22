import SwiftUI

struct NotificationSettingsView: View {
    @Bindable var viewModel: NotificationSettingsViewModel

    @State private var showAddRule = false
    @State private var newRuleState: MonitoredState = .awake
    @State private var newRuleHours = 1
    @State private var newRuleMinutes = 0
    @State private var snoozeMinutes: Double

    init(viewModel: NotificationSettingsViewModel) {
        self.viewModel = viewModel
        self._snoozeMinutes = State(
            initialValue: viewModel.settings.defaultSnoozeInterval / 60
        )
    }

    var body: some View {
        List {
            rulesSection
            snoozeSection
        }
        .navigationTitle("Notifications")
        .sheet(isPresented: $showAddRule) {
            addRuleSheet
        }
    }

    // MARK: - Rules

    private var rulesSection: some View {
        Section {
            ForEach(viewModel.rules) { rule in
                ruleRow(rule)
            }
            .onDelete { offsets in
                for index in offsets {
                    let rule = viewModel.rules[index]
                    Task { await viewModel.deleteRule(id: rule.id) }
                }
            }

            Button {
                showAddRule = true
            } label: {
                Label("Add Rule", systemImage: "plus")
            }
        } header: {
            Text("Alert Rules")
        }
    }

    private func ruleRow(_ rule: NotificationRule) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(
                    "\(rule.monitoredState.label) for \(rule.formattedThreshold)"
                )
                .font(.body)
            }
            Spacer()
            Toggle("", isOn: .init(
                get: { rule.isEnabled },
                set: { _ in Task { await viewModel.toggleRule(id: rule.id) } }
            ))
            .labelsHidden()
        }
    }

    // MARK: - Snooze

    private var snoozeSection: some View {
        Section {
            HStack {
                Text("Snooze Duration")
                Spacer()
                Text("\(Int(snoozeMinutes)) min")
                    .foregroundStyle(.secondary)
            }
            Slider(value: $snoozeMinutes, in: 1...60, step: 1)
                .onChange(of: snoozeMinutes) { _, newValue in
                    Task {
                        await viewModel.updateSnoozeInterval(newValue * 60)
                    }
                }
        } header: {
            Text("Snooze")
        }
    }

    // MARK: - Add Rule Sheet

    private var addRuleSheet: some View {
        NavigationStack {
            Form {
                Picker("When Baz is", selection: $newRuleState) {
                    ForEach(MonitoredState.allCases, id: \.self) { state in
                        Text(state.label).tag(state)
                    }
                }
                Stepper("Hours: \(newRuleHours)", value: $newRuleHours, in: 0...24)
                Stepper(
                    "Minutes: \(newRuleMinutes)",
                    value: $newRuleMinutes,
                    in: 0...59
                )
            }
            .navigationTitle("Add Alert Rule")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showAddRule = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let seconds = TimeInterval(
                            newRuleHours * 3600 + newRuleMinutes * 60
                        )
                        guard seconds > 0 else { return }
                        Task {
                            await viewModel.addRule(
                                monitoredState: newRuleState,
                                durationThreshold: seconds
                            )
                        }
                        showAddRule = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
