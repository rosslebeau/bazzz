import Foundation

struct NotificationSettings: Sendable, Equatable {
    static let defaultID = "default"
    static let defaultSnoozeInterval: TimeInterval = 600  // 10 minutes

    let id: String
    var defaultSnoozeInterval: TimeInterval

    init(
        id: String = NotificationSettings.defaultID,
        defaultSnoozeInterval: TimeInterval = NotificationSettings
            .defaultSnoozeInterval
    ) {
        self.id = id
        self.defaultSnoozeInterval = defaultSnoozeInterval
    }

    var formattedSnoozeInterval: String {
        let minutes = Int(defaultSnoozeInterval) / 60
        return "\(minutes) min"
    }
}
