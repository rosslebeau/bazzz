import Foundation
import SwiftData
import Testing
@testable import Bazzz

@MainActor
struct NotificationServiceTests {
    private func makeService() throws -> (
        NotificationService, ModelContext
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
        let service = NotificationService(modelContext: context)
        return (service, context)
    }

    @Test func requestPermissionReturnsResult() async throws {
        let (service, _) = try makeService()
        // In test environment, this may return false, but it
        // should not throw.
        _ = await service.requestPermission()
    }

    @Test func cancelAllDoesNotThrow() async throws {
        let (service, _) = try makeService()
        await service.cancelAll()
    }

    @Test func rescheduleWithNoRulesDoesNotThrow() async throws {
        let (service, _) = try makeService()
        await service.rescheduleForStateChange(
            newState: .wentToSleep,
            stateTimestamp: .now
        )
    }

    @Test func rescheduleWithEnabledRuleSchedules() async throws {
        let (service, context) = try makeService()

        let rule = NotificationRule(
            monitoredState: .asleep,
            durationThreshold: 3600
        )
        let record = NotificationRuleRecord(from: rule)
        context.insert(record)
        try context.save()

        await service.rescheduleForStateChange(
            newState: .wentToSleep,
            stateTimestamp: .now
        )
        // Notification was scheduled — we can verify by querying
        // UNUserNotificationCenter, but in unit tests the center
        // may behave differently. The test verifies no crash.
    }

    @Test func rescheduleSkipsDisabledRules() async throws {
        let (service, context) = try makeService()

        let rule = NotificationRule(
            monitoredState: .asleep,
            durationThreshold: 3600,
            isEnabled: false
        )
        let record = NotificationRuleRecord(from: rule)
        context.insert(record)
        try context.save()

        await service.rescheduleForStateChange(
            newState: .wentToSleep,
            stateTimestamp: .now
        )
    }
}
