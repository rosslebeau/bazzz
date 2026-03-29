import CloudKit
import Foundation
import SwiftData
import Testing
@testable import Bazzz

@MainActor
struct EventStoreTests {
    private func makeStore() throws -> (EventStore, MockCloudKitService) {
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
        let store = EventStore(
            modelContext: context,
            cloudKitService: mockCloudKit
        )
        return (store, mockCloudKit)
    }

    // MARK: - Add Events

    @Test func addEvent() async throws {
        let (store, _) = try makeStore()

        try await store.add(eventType: .wentToSleep, timestamp: .now)

        #expect(store.events.count == 1)
        #expect(store.events.first?.eventType == .wentToSleep)
        #expect(store.currentState == .wentToSleep)
    }

    @Test func addAlternatingEvents() async throws {
        let (store, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)

        #expect(store.events.count == 2)
        #expect(store.currentState == .wokeUp)
    }

    @Test func addConsecutiveSameTypeThrows() async throws {
        let (store, _) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)

        await #expect(throws: EventStoreError.self) {
            try await store.add(eventType: .wentToSleep, timestamp: t2)
        }
        #expect(store.events.count == 1)
    }

    // MARK: - Edit Events

    @Test func editTimestamp() async throws {
        let (store, _) = try makeStore()
        let originalTime = Date(timeIntervalSince1970: 1000)
        let newTime = Date(timeIntervalSince1970: 500)

        try await store.add(eventType: .wentToSleep, timestamp: originalTime)
        let eventID = store.events.first!.id

        try await store.edit(id: eventID, newTimestamp: newTime)

        #expect(store.events.first?.timestamp == newTime)
    }

    @Test func editNonexistentEventThrows() async throws {
        let (store, _) = try makeStore()

        await #expect(throws: EventStoreError.self) {
            try await store.edit(id: UUID(), newTimestamp: .now)
        }
    }

    // MARK: - Delete Events

    @Test func deleteEvent() async throws {
        let (store, _) = try makeStore()

        try await store.add(eventType: .wentToSleep, timestamp: .now)
        let eventID = store.events.first!.id

        try await store.delete(id: eventID)

        #expect(store.events.isEmpty)
        #expect(store.currentState == nil)
    }

    @Test func deleteNonexistentEventThrows() async throws {
        let (store, _) = try makeStore()

        await #expect(throws: EventStoreError.self) {
            try await store.delete(id: UUID())
        }
    }

    // MARK: - Fetch for Day

    @Test func fetchForDayFiltersCorrectly() async throws {
        let (store, _) = try makeStore()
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
        let (store, mockCloudKit) = try makeStore()
        let t1 = Date(timeIntervalSince1970: 1000)
        let t2 = Date(timeIntervalSince1970: 2000)

        try await store.add(eventType: .wentToSleep, timestamp: t1)
        try await store.add(eventType: .wokeUp, timestamp: t2)
        #expect(store.events.count == 2)

        // Simulate CloudKit only returning the first event (second was deleted on another device)
        let survivingEvent = store.events.sorted().first!
        let ckRecord = survivingEvent.toCKRecord(systemFields: nil)
        mockCloudKit.fetchResult = [ckRecord]

        try await store.fetchAll()

        #expect(store.events.count == 1)
        #expect(store.events.first?.id == survivingEvent.id)
    }

    // MARK: - CloudKit Integration

    @Test func addEventSavesToCloudKit() async throws {
        let (store, mockCloudKit) = try makeStore()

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
