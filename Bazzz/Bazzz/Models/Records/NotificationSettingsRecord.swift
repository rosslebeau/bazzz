import Foundation
import SwiftData

@Model
final class NotificationSettingsRecord {
    var settingsID: String
    var defaultSnoozeInterval: Double

    init(
        settingsID: String = NotificationSettings.defaultID,
        defaultSnoozeInterval: Double = NotificationSettings
            .defaultSnoozeInterval
    ) {
        self.settingsID = settingsID
        self.defaultSnoozeInterval = defaultSnoozeInterval
    }

    convenience init(from settings: NotificationSettings) {
        self.init(
            settingsID: settings.id,
            defaultSnoozeInterval: settings.defaultSnoozeInterval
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
