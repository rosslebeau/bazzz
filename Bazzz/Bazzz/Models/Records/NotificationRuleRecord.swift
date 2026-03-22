import Foundation
import SwiftData

@Model
final class NotificationRuleRecord {
    var ruleID: UUID
    var monitoredStateRaw: String
    var durationThreshold: Double
    var isEnabled: Bool
    var systemFields: Data?

    init(
        ruleID: UUID,
        monitoredStateRaw: String,
        durationThreshold: Double,
        isEnabled: Bool,
        systemFields: Data? = nil
    ) {
        self.ruleID = ruleID
        self.monitoredStateRaw = monitoredStateRaw
        self.durationThreshold = durationThreshold
        self.isEnabled = isEnabled
        self.systemFields = systemFields
    }

    convenience init(from rule: NotificationRule, systemFields: Data? = nil) {
        self.init(
            ruleID: rule.id,
            monitoredStateRaw: rule.monitoredState.rawValue,
            durationThreshold: rule.durationThreshold,
            isEnabled: rule.isEnabled,
            systemFields: systemFields
        )
    }

    func toStruct() -> NotificationRule? {
        guard let state = MonitoredState(rawValue: monitoredStateRaw) else {
            return nil
        }
        return NotificationRule(
            id: ruleID,
            monitoredState: state,
            durationThreshold: durationThreshold,
            isEnabled: isEnabled
        )
    }

    func update(from rule: NotificationRule) {
        monitoredStateRaw = rule.monitoredState.rawValue
        durationThreshold = rule.durationThreshold
        isEnabled = rule.isEnabled
    }
}
