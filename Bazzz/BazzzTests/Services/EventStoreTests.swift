import CloudKit
import Foundation
import SwiftData
import Testing
@testable import Bazzz

@MainActor
struct EventStoreTests {
    private func makeStore() throws -> (
        EventStore, MockCloudKitService, MockNotificationService
    ) {
        let schema = Schema([SleepWakeEventRecord.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: schema,
            configurations: [config]
        )
        let context = ModelContext(container)
        let mockCloudKit = MockCloudKitService()
        let mockNotifications = MockNotificationService()
        let store = EventStore(
            modelContext: context,
            cloudKitService: mockCloudKit
        )
        store.notificationService = mockNotifications
        return (store, mockCloudKit, mockNotifications)
    }

    // MARK: - Init

    @Test func initLoadsExistingLocalData() throws {
        let schema = Schema([SleepWakeEventRecord.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: schema,
            configurations: [config]
        )
        let context = ModelContext(container)

        // Insert a record before creating the store
        let event = SleepWakeEvent(
            timestamp: Date(timeIntervalSince1970: 1000),
            eventType: .wentToSleep
        )
        context.insert(SleepWakeEventRecord(from: event))
        try context.save()

        let mockCloudKit = MockCloudKitService()
        let store = EventStore(
            modelContext: context,
            cloudKitService: mockCloudKit
        )

        #expect(store.events.count == 1)
        #expect(store.currentState == .wentToSleep)
    }

    // MARK: - Add Events

    @Test func addEvent() async throws {
        let (store, _, _) = try makeStore()

        try await store.add(eventType: .wentToSleep, timestamp: .now)

        #expect(store.events.count == 1)
        #expect(store.events.first?.eventType == .wentToSleep)
        #expect(store.currentState == .wentToSleep)
    }

    @Test func addAlternatingEvents() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)

        #expect(store.events.count == 2)
        #expect(store.currentState == .wokeUp)
    }

    @Test func addConsecutiveSameTypeThrows() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)

        await #expect(throws: EventStoreError.self) {
            try await store.add(eventType: .wentToSleep, timestamp: t2)
        }
        #expect(store.events.count == 1)
    }

    // MARK: - Add Validation

    @Test func addRejectsSameTypeBeforeExistingNeighbor() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)

        // Insert a sleep between them — next neighbor is wake, prev is sleep
        await #expect(throws: EventStoreError.self) {
            try await store.add(
                eventType: .wentToSleep,
                timestamp: Date(timeIntervalSince1970: 1500)
            )
        }
        #expect(store.events.count == 2)
    }

    @Test func addRejectsSameTypeAfterExistingNeighbor() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)

        // Insert a wake between them — prev is sleep (ok), next is wake (collision)
        await #expect(throws: EventStoreError.self) {
            try await store.add(
                eventType: .wokeUp,
                timestamp: Date(timeIntervalSince1970: 1500)
            )
        }
        #expect(store.events.count == 2)
    }

    @Test func addWithPastTimestampChecksInsertionPosition() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 3000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)

        // Add a wake event with a past timestamp before the first event.
        // Prev: none, next: sleep — should be allowed
        try await store.add(
            eventType: .wokeUp,
            timestamp: Date(timeIntervalSince1970: 500)
        )
        #expect(store.events.count == 3)
    }

    // MARK: - Edit Events

    @Test func editTimestamp() async throws {
        let (store, _, _) = try makeStore()
        let originalTime = Date(timeIntervalSince1970: 1000)
        let newTime = Date(timeIntervalSince1970: 500)

        try await store.add(eventType: .wentToSleep, timestamp: originalTime)
        let eventID = store.events.first!.id

        try await store.edit(id: eventID, newTimestamp: newTime)

        #expect(store.events.first?.timestamp == newTime)
    }

    @Test func editNonexistentEventThrows() async throws {
        let (store, _, _) = try makeStore()

        await #expect(throws: EventStoreError.self) {
            try await store.edit(id: UUID(), newTimestamp: .now)
        }
    }

    @Test func editWithoutChangingSortPosition() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)
        let t3 = Date(timeIntervalSince1970: 3000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        try await store.add(eventType: .wentToSleep, timestamp: t3)

        // Small adjustment to middle event — stays between same neighbors
        let middleID = store.events.sorted()[1].id
        let newTime = Date(timeIntervalSince1970: 2500)
        try await store.edit(id: middleID, newTimestamp: newTime)

        let edited = store.events.first(where: { $0.id == middleID })
        #expect(edited?.timestamp == newTime)
    }

    @Test func editOnlyEvent() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        let eventID = store.events.first!.id

        try await store.edit(
            id: eventID,
            newTimestamp: Date(timeIntervalSince1970: 5000)
        )
        #expect(store.events.first?.timestamp == Date(timeIntervalSince1970: 5000))
    }

    @Test func editOneOfTwoEvents() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)

        // Move first event to after the second — swaps order, but types alternate
        let firstID = store.events.sorted()[0].id
        try await store.edit(
            id: firstID,
            newTimestamp: Date(timeIntervalSince1970: 3000)
        )

        let sorted = store.events.sorted()
        #expect(sorted[0].eventType == .wokeUp)
        #expect(sorted[1].eventType == .wentToSleep)
    }

    @Test func editRejectsMoveThatCreatesCollisionAtNewPosition() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)
        let t3 = Date(timeIntervalSince1970: 3000)
        let t4 = Date(timeIntervalSince1970: 4000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        try await store.add(eventType: .wentToSleep, timestamp: t3)
        try await store.add(eventType: .wokeUp, timestamp: t4)

        // Move the first sleep to between the second sleep and wake
        // Would create: [wake, sleep, sleep, wake] at the new position
        let firstID = store.events.sorted()[0].id

        await #expect(throws: EventStoreError.self) {
            try await store.edit(
                id: firstID,
                newTimestamp: Date(timeIntervalSince1970: 3500)
            )
        }

        // Verify rollback
        let event = store.events.first(where: { $0.id == firstID })
        #expect(event?.timestamp == t1)
    }

    @Test func editRejectsMoveThatLeavesOldNeighborsColliding() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)
        let t3 = Date(timeIntervalSince1970: 3000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        try await store.add(eventType: .wentToSleep, timestamp: t3)

        // Move the middle wake to before the first sleep
        // Old neighbors (sleep, sleep) become adjacent
        let middleID = store.events.sorted()[1].id

        await #expect(throws: EventStoreError.self) {
            try await store.edit(
                id: middleID,
                newTimestamp: Date(timeIntervalSince1970: 500)
            )
        }

        // Verify rollback
        let middleEvent = store.events.first(where: { $0.id == middleID })
        #expect(middleEvent?.timestamp == t2)
    }

    @Test func editAllowsMoveThatKeepsAlternation() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)
        let t3 = Date(timeIntervalSince1970: 3000)
        let t4 = Date(timeIntervalSince1970: 4000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        try await store.add(eventType: .wentToSleep, timestamp: t3)
        try await store.add(eventType: .wokeUp, timestamp: t4)

        // Move the second wake earlier — still after second sleep, before end
        let lastID = store.events.sorted()[3].id
        let newTime = Date(timeIntervalSince1970: 3500)
        try await store.edit(id: lastID, newTimestamp: newTime)

        let event = store.events.first(where: { $0.id == lastID })
        #expect(event?.timestamp == newTime)
    }

    @Test func editFirstEventToAfterLast() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)
        let t3 = Date(timeIntervalSince1970: 3000)
        let t4 = Date(timeIntervalSince1970: 4000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        try await store.add(eventType: .wentToSleep, timestamp: t3)
        try await store.add(eventType: .wokeUp, timestamp: t4)

        // Move first sleep to after last wake — sleep at end is fine
        // Result: [wake, sleep, wake, sleep]
        let firstID = store.events.sorted()[0].id
        try await store.edit(
            id: firstID,
            newTimestamp: Date(timeIntervalSince1970: 5000)
        )

        let sorted = store.events.sorted()
        #expect(sorted[0].eventType == .wokeUp)
        #expect(sorted[3].eventType == .wentToSleep)
    }

    @Test func editLastEventToBeforeFirst() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)
        let t3 = Date(timeIntervalSince1970: 3000)
        let t4 = Date(timeIntervalSince1970: 4000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        try await store.add(eventType: .wentToSleep, timestamp: t3)
        try await store.add(eventType: .wokeUp, timestamp: t4)

        // Move last wake to before first sleep — wake at start is fine
        // Result: [wake, sleep, wake, sleep]
        let lastID = store.events.sorted()[3].id
        try await store.edit(
            id: lastID,
            newTimestamp: Date(timeIntervalSince1970: 500)
        )

        let sorted = store.events.sorted()
        #expect(sorted[0].eventType == .wokeUp)
        #expect(sorted[3].eventType == .wentToSleep)
    }

    // MARK: - Delete Events

    @Test func deleteEvent() async throws {
        let (store, _, _) = try makeStore()

        try await store.add(eventType: .wentToSleep, timestamp: .now)
        let eventID = store.events.first!.id

        try await store.delete(id: eventID)

        #expect(store.events.isEmpty)
        #expect(store.currentState == nil)
    }

    @Test func deleteNonexistentEventThrows() async throws {
        let (store, _, _) = try makeStore()

        await #expect(throws: EventStoreError.self) {
            try await store.delete(id: UUID())
        }
    }

    @Test func deleteFirstOfTwo() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)

        let firstID = store.events.sorted()[0].id
        try await store.delete(id: firstID)

        #expect(store.events.count == 1)
        #expect(store.events.first?.eventType == .wokeUp)
    }

    @Test func deleteLastOfTwo() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)

        let lastID = store.events.sorted()[1].id
        try await store.delete(id: lastID)

        #expect(store.events.count == 1)
        #expect(store.events.first?.eventType == .wentToSleep)
    }

    @Test func deleteMiddleRejectsWhenNeighborsCollide() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)
        let t3 = Date(timeIntervalSince1970: 3000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        try await store.add(eventType: .wentToSleep, timestamp: t3)

        // Deleting the wake would leave two sleeps adjacent
        let middleID = store.events.sorted()[1].id

        await #expect(throws: EventStoreError.self) {
            try await store.delete(id: middleID)
        }
        #expect(store.events.count == 3)
    }

    @Test func deleteMiddleAllowedWhenNeighborsAlternate() async throws {
        let (store, _, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)
        let t3 = Date(timeIntervalSince1970: 3000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        try await store.add(eventType: .wentToSleep, timestamp: t3)

        // Deleting the first sleep — wake and sleep remain, which alternate
        let firstID = store.events.sorted()[0].id
        try await store.delete(id: firstID)

        #expect(store.events.count == 2)
        let sorted = store.events.sorted()
        #expect(sorted[0].eventType == .wokeUp)
        #expect(sorted[1].eventType == .wentToSleep)
    }

    // MARK: - Fetch for Day

    @Test func fetchForDayFiltersCorrectly() async throws {
        let (store, _, _) = try makeStore()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let todayNoon = calendar.date(
            byAdding: .hour, value: 12, to: today
        )!
        let yesterday = calendar.date(
            byAdding: .day, value: -1, to: todayNoon
        )!

        try await store.add(eventType: .wentToSleep, timestamp: yesterday)
        try await store.add(eventType: .wokeUp, timestamp: todayNoon)

        let todayEvents = store.fetchForDay(today)
        #expect(todayEvents.count == 1)
        #expect(todayEvents.first?.eventType == .wokeUp)
    }

    // MARK: - Sync Deletion

    @Test func fetchAllRemovesLocalRecordsDeletedFromCloudKit() async throws {
        let (store, mockCloudKit, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        #expect(store.events.count == 2)

        // Wait for background CloudKit saves to set systemFields
        try await Task.sleep(for: .milliseconds(100))

        // Simulate CloudKit only returning the first event (second was deleted on another device)
        let survivingEvent = store.events.sorted().first!
        let ckRecord = survivingEvent.toCKRecord(systemFields: nil)
        mockCloudKit.fetchResult = [ckRecord]

        try await store.fetchAll()

        #expect(store.events.count == 1)
        #expect(store.events.first?.id == survivingEvent.id)
    }

    @Test func fetchAllPreservesUnsyncedLocalEvents() async throws {
        let (store, mockCloudKit, _) = try makeStore()

        // Prevent CloudKit save from completing so systemFields stays nil
        mockCloudKit.shouldThrowOnSave = true
        mockCloudKit.saveError = CKError(.networkFailure)

        try await store.add(eventType: .wentToSleep, timestamp: .now)
        #expect(store.events.count == 1)

        // Wait for background task to fail
        try await Task.sleep(for: .milliseconds(100))

        // fetchAll returns empty — but local event has no systemFields
        // so it should NOT be deleted
        mockCloudKit.fetchResult = []
        mockCloudKit.shouldThrowOnSave = false

        try await store.fetchAll()

        #expect(store.events.count == 1)
    }

    // MARK: - Notification Scheduling

    @Test func addEventReschedulesNotifications() async throws {
        let (store, _, mockNotifications) = try makeStore()
        let timestamp = Date(timeIntervalSince1970: 1000)

        try await store.add(eventType: .wentToSleep, timestamp: timestamp)

        #expect(mockNotifications.rescheduleCallCount == 1)
        #expect(mockNotifications.lastNewState == .wentToSleep)
        #expect(mockNotifications.lastStateTimestamp == timestamp)
    }

    @Test func editEventReschedulesNotifications() async throws {
        let (store, _, mockNotifications) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        let eventID = store.events.first!.id
        mockNotifications.rescheduleCallCount = 0

        let newTime = Date(timeIntervalSince1970: 500)
        try await store.edit(id: eventID, newTimestamp: newTime)

        #expect(mockNotifications.rescheduleCallCount == 1)
        #expect(mockNotifications.lastNewState == .wentToSleep)
        #expect(mockNotifications.lastStateTimestamp == newTime)
    }

    @Test func deleteEventReschedulesNotifications() async throws {
        let (store, _, mockNotifications) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        mockNotifications.rescheduleCallCount = 0

        // Delete the latest event — should reschedule for the remaining event
        let latestID = store.events.sorted().last!.id
        try await store.delete(id: latestID)

        #expect(mockNotifications.rescheduleCallCount == 1)
        #expect(mockNotifications.lastNewState == .wentToSleep)
        #expect(mockNotifications.lastStateTimestamp == t1)
    }

    @Test func deleteLastEventCancelsAllNotifications() async throws {
        let (store, _, mockNotifications) = try makeStore()

        try await store.add(eventType: .wentToSleep, timestamp: .now)
        let eventID = store.events.first!.id
        mockNotifications.cancelAllCallCount = 0

        try await store.delete(id: eventID)

        #expect(mockNotifications.cancelAllCallCount == 1)
    }

    @Test func fetchAllReschedulesNotifications() async throws {
        let (store, mockCloudKit, mockNotifications) = try makeStore()

        let event = SleepWakeEvent(
            timestamp: Date(timeIntervalSince1970: 5000),
            eventType: .wentToSleep
        )
        mockCloudKit.fetchResult = [event.toCKRecord(systemFields: nil)]

        try await store.fetchAll()

        #expect(mockNotifications.rescheduleCallCount == 1)
        #expect(mockNotifications.lastNewState == .wentToSleep)
    }

    // MARK: - CloudKit Integration

    @Test func addEventSavesToCloudKit() async throws {
        let (store, mockCloudKit, _) = try makeStore()

        try await store.add(eventType: .wentToSleep, timestamp: .now)

        // Give the background Task a moment to execute
        try await Task.sleep(for: .milliseconds(100))

        #expect(mockCloudKit.savedRecords.count == 1)
        #expect(
            mockCloudKit.savedRecords.first?.recordType
                == SleepWakeEvent.recordType
        )
    }
}
