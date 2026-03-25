import CloudKit
import OSLog
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    var subscriptionManager: CloudKitSubscriptionManager?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        application.registerForRemoteNotifications()
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        AppLogger.sync.notice("Registered for remote notifications")
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        AppLogger.sync.error(
            "Failed to register for remote notifications: \(error.localizedDescription)"
        )
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        AppLogger.sync.notice("Received remote notification")
        Task { @MainActor in
            guard let manager = subscriptionManager else {
                AppLogger.sync.warning("No subscription manager — ignoring push")
                completionHandler(.noData)
                return
            }
            await manager.handleRemoteNotification(userInfo)
            completionHandler(.newData)
        }
    }
}
