import Foundation
import OSLog
import SwiftData
import UserNotifications

@MainActor
final class NotificationService: NotificationServiceProtocol {
    private let center = UNUserNotificationCenter.current()
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func rescheduleForStateChange(
        newState: EventType,
        stateTimestamp: Date
    ) async {
        let start = ContinuousClock.now
        await cancelNotificationsForState(newState.opposite)

        let rules = fetchEnabledRules()
        let monitoredRaw = newState.isAsleep
            ? MonitoredState.asleep.rawValue
            : MonitoredState.awake.rawValue
        let matchingRules = rules.filter {
            $0.monitoredState.rawValue == monitoredRaw
        }

        for rule in matchingRules {
            let elapsed = Date.now.timeIntervalSince(stateTimestamp)
            let remaining = rule.durationThreshold - elapsed
            guard remaining > 0 else { continue }

            let identifier =
                "state-\(monitoredRaw)-rule-\(rule.id.uuidString)"
            let content = UNMutableNotificationContent()
            content.title = "Bazzz"
            content.body =
                "Baz has been \(rule.monitoredState.label.lowercased()) for \(rule.formattedThreshold)"
            content.sound = .default
            content.categoryIdentifier = NotificationDelegate.categoryID

            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: remaining,
                repeats: false
            )
            let request = UNNotificationRequest(
                identifier: identifier,
                content: content,
                trigger: trigger
            )

            do {
                try await center.add(request)
                AppLogger.notifications.info(
                    "Scheduled notification '\(identifier)' in \(remaining)s"
                )
            } catch {
                AppLogger.notifications.error(
                    "Failed to schedule '\(identifier)': \(error.localizedDescription)"
                )
            }
        }

        let duration = ContinuousClock.now - start
        AppLogger.notifications.info(
            "Rescheduled \(matchingRules.count) notifications in \(duration)"
        )
    }

    func cancelAll() async {
        center.removeAllPendingNotificationRequests()
        AppLogger.notifications.info("Cancelled all pending notifications")
    }

    func requestPermission() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(
                options: [.alert, .sound, .badge]
            )
            AppLogger.notifications.info(
                "Notification permission \(granted ? "granted" : "denied")"
            )
            return granted
        } catch {
            AppLogger.notifications.error(
                "Permission request failed: \(error.localizedDescription)"
            )
            return false
        }
    }

    private func cancelNotificationsForState(
        _ state: EventType
    ) async {
        let statePrefix =
            "state-\(state.isAsleep ? MonitoredState.asleep.rawValue : MonitoredState.awake.rawValue)"
        let pending = await center.pendingNotificationRequests()
        let toCancel = pending
            .filter { $0.identifier.hasPrefix(statePrefix) }
            .map(\.identifier)
        if !toCancel.isEmpty {
            center.removePendingNotificationRequests(
                withIdentifiers: toCancel
            )
            AppLogger.notifications.info(
                "Cancelled \(toCancel.count) notifications for \(statePrefix)"
            )
        }
    }

    private func fetchEnabledRules() -> [NotificationRule] {
        let descriptor = FetchDescriptor<NotificationRuleRecord>(
            predicate: #Predicate { $0.isEnabled == true }
        )
        let records = (try? modelContext.fetch(descriptor)) ?? []
        return records.compactMap { $0.toStruct() }
    }
}
