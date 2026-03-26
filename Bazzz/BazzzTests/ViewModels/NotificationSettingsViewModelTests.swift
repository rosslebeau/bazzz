import Foundation
import SwiftData
import Testing
@testable import Bazzz

@MainActor
struct NotificationSettingsViewModelTests {
    private func makeViewModel() throws -> NotificationSettingsViewModel {
        let schema = Schema([
            NotificationRuleRecord.self,
            NotificationSettingsRecord.self,
        ])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: schema,
            configurations: [config]
        )
        let context = ModelContext(container)
        return NotificationSettingsViewModel(modelContext: context)
    }

    // MARK: - Rule CRUD

    @Test func addRule() throws {
        let vm = try makeViewModel()

        vm.addRule(monitoredState: .awake, durationThreshold: 7200)

        #expect(vm.rules.count == 1)
        #expect(vm.rules.first?.monitoredState == .awake)
        #expect(vm.rules.first?.durationThreshold == 7200)
    }

    @Test func toggleRule() throws {
        let vm = try makeViewModel()

        vm.addRule(monitoredState: .asleep, durationThreshold: 3600)
        let ruleID = vm.rules.first!.id

        vm.toggleRule(id: ruleID)

        #expect(vm.rules.first?.isEnabled == false)

        vm.toggleRule(id: ruleID)

        #expect(vm.rules.first?.isEnabled == true)
    }

    @Test func deleteRule() throws {
        let vm = try makeViewModel()

        vm.addRule(monitoredState: .awake, durationThreshold: 7200)
        let ruleID = vm.rules.first!.id

        vm.deleteRule(id: ruleID)

        #expect(vm.rules.isEmpty)
    }

    // MARK: - Snooze Interval

    @Test func defaultSnoozeInterval() throws {
        let vm = try makeViewModel()

        #expect(vm.settings.defaultSnoozeInterval == 600)
    }

    @Test func updateSnoozeInterval() throws {
        let vm = try makeViewModel()

        vm.updateSnoozeInterval(900)

        #expect(vm.settings.defaultSnoozeInterval == 900)
    }
}
