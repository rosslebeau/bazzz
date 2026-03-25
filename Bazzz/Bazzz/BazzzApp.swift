import OSLog
import SwiftData
import SwiftUI
import UIKit
import UserNotifications

@main
struct BazzzApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @State private var eventStore: EventStore
    @State private var subscriptionManager: CloudKitSubscriptionManager
    @State private var sleepTrackingVM: SleepTrackingViewModel
    @State private var timelineVM: TimelineViewModel
    @State private var notificationSettingsVM: NotificationSettingsViewModel
    @State private var notificationDelegate: NotificationDelegate
    @State private var notificationService: NotificationService
    @State private var syncMonitor: SyncMonitor
    @State private var syncIndicatorState: SyncIndicatorState

    init() {
        let schema = Schema([
            SleepWakeEventRecord.self,
            NotificationRuleRecord.self,
            NotificationSettingsRecord.self,
        ])
        let config = ModelConfiguration(
            schema: schema,
            cloudKitDatabase: .none
        )
        let container: ModelContainer
        do {
            container = try ModelContainer(
                for: schema,
                configurations: [config]
            )
        } catch {
            AppLogger.sync.error(
                "ModelContainer failed: \(error.localizedDescription)"
            )
            let fallbackConfig = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
            container = try! ModelContainer(
                for: schema,
                configurations: [fallbackConfig]
            )
        }
        let context = ModelContext(container)
        context.autosaveEnabled = true

        let cloudKitService = CloudKitService()

        let store = EventStore(
            modelContext: context,
            cloudKitService: cloudKitService
        )

        let notifService = NotificationService(modelContext: context)
        store.notificationService = notifService

        let notifDelegate = NotificationDelegate(modelContext: context)

        let monitor = SyncMonitor()

        let subManager = CloudKitSubscriptionManager(
            eventStore: store,
            syncMonitor: monitor
        )

        let indicatorState = SyncIndicatorState(syncMonitor: monitor, minimumDisplayDuration: .seconds(10)) // TODO: revert to default
        monitor.onPhaseChange = { [weak indicatorState] in
            indicatorState?.update()
        }
        self._syncMonitor = State(initialValue: monitor)
        self._syncIndicatorState = State(initialValue: indicatorState)
        self._eventStore = State(initialValue: store)
        self._subscriptionManager = State(initialValue: subManager)
        self._sleepTrackingVM = State(
            initialValue: SleepTrackingViewModel(eventStore: store)
        )
        self._timelineVM = State(
            initialValue: TimelineViewModel(eventStore: store)
        )
        self._notificationSettingsVM = State(
            initialValue: NotificationSettingsViewModel(
                modelContext: context,
                cloudKitService: cloudKitService
            )
        )
        self._notificationDelegate = State(initialValue: notifDelegate)
        self._notificationService = State(initialValue: notifService)

    }

    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("Track", systemImage: "pawprint.fill") {
                    SleepTrackingView(viewModel: sleepTrackingVM, syncState: syncIndicatorState)
                }
                Tab("Timeline", systemImage: "clock.fill") {
                    TimelineView(viewModel: timelineVM)
                }
                Tab("Alerts", systemImage: "bell.fill") {
                    NavigationStack {
                        NotificationSettingsView(
                            viewModel: notificationSettingsVM
                        )
                    }
                }
            }
            .overlay(alignment: .top) {
                SyncIndicatorView(state: syncIndicatorState)
                    .padding(.top, 60)
            }
            .task {
                UNUserNotificationCenter.current().delegate =
                    notificationDelegate
                NotificationDelegate.registerCategories()
                _ = await notificationService.requestPermission()
                appDelegate.subscriptionManager = subscriptionManager
                await subscriptionManager.registerSubscriptions()
                await syncMonitor.trackSync { [eventStore, notificationSettingsVM] in
                    try await eventStore.fetchAll()
                    await notificationSettingsVM.fetchFromCloudKit()
                }
                timelineVM.loadToday()
            }
            .onReceive(
                NotificationCenter.default.publisher(
                    for: UIScene.didActivateNotification
                )
            ) { _ in
                Task {
                    await syncMonitor.trackSync { [eventStore, notificationSettingsVM] in
                        try await eventStore.fetchAll()
                        await notificationSettingsVM.fetchFromCloudKit()
                    }
                    timelineVM.refresh()
                }
            }
        }
    }
}
