import OSLog
import SwiftData
import UIKit
import UserNotifications

@MainActor
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let categoryID = "stateAlert"
    static let snoozeActionID = "snooze"

    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        super.init()
    }

    static func registerCategories() {
        let snoozeAction = UNNotificationAction(
            identifier: snoozeActionID,
            title: "Snooze",
            options: []
        )
        let category = UNNotificationCategory(
            identifier: categoryID,
            actions: [snoozeAction],
            intentIdentifiers: []
        )
        UNUserNotificationCenter.current()
            .setNotificationCategories([category])
        AppLogger.notifications.info("Registered notification categories")
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let actionID = response.actionIdentifier
        let originalContent = response.notification.request.content
        let originalID = response.notification.request.identifier

        if actionID == Self.snoozeActionID {
            Task { @MainActor in
                let snoozeInterval = fetchSnoozeInterval()

                let content = UNMutableNotificationContent()
                content.title = originalContent.title
                content.body = originalContent.body
                content.sound = .default
                content.categoryIdentifier = Self.categoryID

                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: snoozeInterval,
                    repeats: false
                )
                let request = UNNotificationRequest(
                    identifier: "\(originalID)-snooze",
                    content: content,
                    trigger: trigger
                )

                do {
                    try await center.add(request)
                    AppLogger.notifications.info(
                        "Snoozed '\(originalID)' for \(snoozeInterval)s"
                    )
                } catch {
                    AppLogger.notifications.error(
                        "Failed to snooze '\(originalID)': \(error.localizedDescription)"
                    )
                }
                completionHandler()
            }
        } else {
            completionHandler()
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler:
            @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    private func fetchSnoozeInterval() -> TimeInterval {
        let descriptor = FetchDescriptor<NotificationSettingsRecord>()
        let records = (try? modelContext.fetch(descriptor)) ?? []
        return records.first?.defaultSnoozeInterval
            ?? NotificationSettings.defaultSnoozeInterval
    }
}
