import CloudKit
import OSLog
import UIKit

@MainActor
final class CloudKitSubscriptionManager: Sendable {
    private let containerIdentifier: String
    private let eventStore: EventStore
    private let syncMonitor: SyncMonitor
    private var _database: CKDatabase?

    private var database: CKDatabase {
        if let db = _database { return db }
        let container = CKContainer(identifier: containerIdentifier)
        let db = container.publicCloudDatabase
        _database = db
        return db
    }

    init(
        containerIdentifier: String = "iCloud.com.bazzz.app",
        eventStore: EventStore,
        syncMonitor: SyncMonitor
    ) {
        self.containerIdentifier = containerIdentifier
        self.eventStore = eventStore
        self.syncMonitor = syncMonitor
    }

    func registerSubscriptions() async {
        await registerSubscription(
            id: "sleep-wake-event-changes",
            recordType: SleepWakeEvent.recordType,
            options: [
                .firesOnRecordCreation,
                .firesOnRecordUpdate,
                .firesOnRecordDeletion,
            ]
        )
    }

    func handleRemoteNotification(
        _ userInfo: [AnyHashable: Any]
    ) async {
        let notification = CKNotification(
            fromRemoteNotificationDictionary: userInfo
        )
        guard notification?.notificationType == .query else { return }

        AppLogger.sync.notice("Received CloudKit push notification")
        await syncMonitor.trackSync { [eventStore] in
            try await eventStore.fetchAll()
        }
    }

    private func registerSubscription(
        id: String,
        recordType: CKRecord.RecordType,
        options: CKQuerySubscription.Options
    ) async {
        let subscription = CKQuerySubscription(
            recordType: recordType,
            predicate: NSPredicate(value: true),
            subscriptionID: id,
            options: options
        )
        let notificationInfo = CKSubscription.NotificationInfo()
        notificationInfo.shouldSendContentAvailable = true
        subscription.notificationInfo = notificationInfo

        do {
            try await database.save(subscription)
            AppLogger.sync.notice(
                "Registered subscription '\(id)' for \(recordType)"
            )
        } catch let error as CKError where error.code == .serverRejectedRequest {
            AppLogger.sync.notice(
                "Subscription '\(id)' already exists"
            )
        } catch {
            AppLogger.sync.error(
                "Failed to register subscription '\(id)': \(error.localizedDescription)"
            )
        }
    }
}
