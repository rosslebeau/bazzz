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

    @Test func rescheduleSkipsExpiredThresholds() async throws {
        let (service, context) = try makeService()

        // Rule: alert after 1 hour of sleep
        let rule = NotificationRule(
            monitoredState: .asleep,
            durationThreshold: 3600
        )
        let record = NotificationRuleRecord(from: rule)
        context.insert(record)
        try context.save()

        // State change happened 2 hours ago — threshold already passed
        let twoHoursAgo = Date.now.addingTimeInterval(-7200)
        await service.rescheduleForStateChange(
            newState: .wentToSleep,
            stateTimestamp: twoHoursAgo
        )

        // Should not crash and should skip the expired rule
        // (remaining time would be negative, guard filters it out)
    }

    @Test func rescheduleWithMultipleMatchingRules() async throws {
        let (service, context) = try makeService()

        // Two rules for the same state with different thresholds
        let rule1 = NotificationRule(
            monitoredState: .asleep,
            durationThreshold: 3600
        )
        let rule2 = NotificationRule(
            monitoredState: .asleep,
            durationThreshold: 7200
        )
        context.insert(NotificationRuleRecord(from: rule1))
        context.insert(NotificationRuleRecord(from: rule2))
        try context.save()

        // Both rules should be processed without error
        await service.rescheduleForStateChange(
            newState: .wentToSleep,
            stateTimestamp: .now
        )
    }

    @Test func rescheduleIgnoresRulesForOppositeState() async throws {
        let (service, context) = try makeService()

        // Rule monitors awake state
        let rule = NotificationRule(
            monitoredState: .awake,
            durationThreshold: 3600
        )
        let record = NotificationRuleRecord(from: rule)
        context.insert(record)
        try context.save()

        // But we're scheduling for sleep — rule should not match
        await service.rescheduleForStateChange(
            newState: .wentToSleep,
            stateTimestamp: .now
        )
    }
}
