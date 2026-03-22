import Foundation
import SwiftData
import Testing
@testable import Bazzz

@MainActor
struct NotificationSettingsViewModelTests {
    private func makeViewModel() throws -> (
        NotificationSettingsViewModel, MockCloudKitService
    ) {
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
        let mockCloudKit = MockCloudKitService()
        let vm = NotificationSettingsViewModel(
            modelContext: context,
            cloudKitService: mockCloudKit
        )
        return (vm, mockCloudKit)
    }

    // MARK: - Rule CRUD

    @Test func addRule() async throws {
        let (vm, _) = try makeViewModel()

        await vm.addRule(monitoredState: .awake, durationThreshold: 7200)

        #expect(vm.rules.count == 1)
        #expect(vm.rules.first?.monitoredState == .awake)
        #expect(vm.rules.first?.durationThreshold == 7200)
    }

    @Test func toggleRule() async throws {
        let (vm, _) = try makeViewModel()

        await vm.addRule(monitoredState: .asleep, durationThreshold: 3600)
        let ruleID = vm.rules.first!.id

        await vm.toggleRule(id: ruleID)

        #expect(vm.rules.first?.isEnabled == false)

        await vm.toggleRule(id: ruleID)

        #expect(vm.rules.first?.isEnabled == true)
    }

    @Test func deleteRule() async throws {
        let (vm, _) = try makeViewModel()

        await vm.addRule(monitoredState: .awake, durationThreshold: 7200)
        let ruleID = vm.rules.first!.id

        await vm.deleteRule(id: ruleID)

        #expect(vm.rules.isEmpty)
    }

    // MARK: - Snooze Interval

    @Test func defaultSnoozeInterval() throws {
        let (vm, _) = try makeViewModel()

        #expect(vm.settings.defaultSnoozeInterval == 600)
    }

    @Test func updateSnoozeInterval() async throws {
        let (vm, _) = try makeViewModel()

        await vm.updateSnoozeInterval(900)

        #expect(vm.settings.defaultSnoozeInterval == 900)
    }

    // MARK: - CloudKit Sync

    @Test func addRuleSavesToCloudKit() async throws {
        let (vm, mockCloudKit) = try makeViewModel()

        await vm.addRule(monitoredState: .awake, durationThreshold: 3600)

        try await Task.sleep(for: .milliseconds(100))

        #expect(mockCloudKit.savedRecords.count >= 1)
    }
}
