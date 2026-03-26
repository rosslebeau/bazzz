import Foundation
import Testing
@testable import Bazzz

struct NotificationRuleTests {

    // MARK: - Struct Init

    @Test func initWithDefaults() {
        let rule = NotificationRule(
            monitoredState: .awake,
            durationThreshold: 7200
        )
        #expect(rule.monitoredState == .awake)
        #expect(rule.durationThreshold == 7200)
        #expect(rule.isEnabled == true)
    }

    // MARK: - SwiftData Record Mapping

    @Test func recordBidirectionalMapping() {
        let rule = NotificationRule(
            monitoredState: .awake,
            durationThreshold: 5400,
            isEnabled: true
        )
        let record = NotificationRuleRecord(from: rule)

        #expect(record.ruleID == rule.id)
        #expect(record.monitoredStateRaw == "awake")
        #expect(record.durationThreshold == 5400)
        #expect(record.isEnabled == true)

        let restored = record.toStruct()
        #expect(restored?.id == rule.id)
        #expect(restored?.monitoredState == .awake)
    }

    // MARK: - Formatted Threshold

    @Test func formattedThreshold() {
        let rule1 = NotificationRule(
            monitoredState: .awake,
            durationThreshold: 7200
        )
        #expect(rule1.formattedThreshold == "2h 0m")

        let rule2 = NotificationRule(
            monitoredState: .asleep,
            durationThreshold: 5400
        )
        #expect(rule2.formattedThreshold == "1h 30m")

        let rule3 = NotificationRule(
            monitoredState: .awake,
            durationThreshold: 300
        )
        #expect(rule3.formattedThreshold == "5m")
    }
}
