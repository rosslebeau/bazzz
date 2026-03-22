import Foundation
import SwiftData

@Model
final class NotificationSettingsRecord {
    var settingsID: String
    var defaultSnoozeInterval: Double
    var systemFields: Data?

    init(
        settingsID: String = NotificationSettings.defaultID,
        defaultSnoozeInterval: Double = NotificationSettings
            .defaultSnoozeInterval,
        systemFields: Data? = nil
    ) {
        self.settingsID = settingsID
        self.defaultSnoozeInterval = defaultSnoozeInterval
        self.systemFields = systemFields
    }

    convenience init(
        from settings: NotificationSettings,
        systemFields: Data? = nil
    ) {
        self.init(
            settingsID: settings.id,
            defaultSnoozeInterval: settings.defaultSnoozeInterval,
            systemFields: systemFields
        )
    }

    func toStruct() -> NotificationSettings {
        NotificationSettings(
            id: settingsID,
            defaultSnoozeInterval: defaultSnoozeInterval
        )
    }

    func update(from settings: NotificationSettings) {
        defaultSnoozeInterval = settings.defaultSnoozeInterval
    }
}
