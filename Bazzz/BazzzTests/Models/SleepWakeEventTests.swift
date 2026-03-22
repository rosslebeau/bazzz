import CloudKit
import Foundation
import Testing
@testable import Bazzz

struct SleepWakeEventTests {

    // MARK: - Struct Init

    @Test func initWithDefaults() {
        let event = SleepWakeEvent(eventType: .wentToSleep)
        #expect(event.eventType == .wentToSleep)
        #expect(event.timestamp <= .now)
        #expect(event.createdAt <= .now)
    }

    @Test func initWithExplicitValues() {
        let id = UUID()
        let timestamp = Date(timeIntervalSince1970: 1_000_000)
        let createdAt = Date(timeIntervalSince1970: 999_999)
        let event = SleepWakeEvent(
            id: id,
            timestamp: timestamp,
            eventType: .wokeUp,
            createdAt: createdAt
        )
        #expect(event.id == id)
        #expect(event.timestamp == timestamp)
        #expect(event.eventType == .wokeUp)
        #expect(event.createdAt == createdAt)
    }

    // MARK: - CloudKitRecordable Round-Trip

    @Test func cloudKitRoundTrip() throws {
        let original = SleepWakeEvent(
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            eventType: .wentToSleep
        )
        let ckRecord = original.toCKRecord(systemFields: nil)

        #expect(ckRecord.recordType == SleepWakeEvent.recordType)
        #expect(ckRecord["eventType"] as? String == "wentToSleep")
        #expect(ckRecord["id"] as? String == original.id.uuidString)

        let restored = try SleepWakeEvent(record: ckRecord)
        #expect(restored.id == original.id)
        #expect(restored.timestamp == original.timestamp)
        #expect(restored.eventType == original.eventType)
        #expect(restored.createdAt == original.createdAt)
    }

    @Test func cloudKitMissingFieldThrows() {
        let ckRecord = CKRecord(recordType: SleepWakeEvent.recordType)
        #expect(throws: CloudKitRecordError.self) {
            try SleepWakeEvent(record: ckRecord)
        }
    }

    @Test func cloudKitInvalidEnumThrows() {
        let ckRecord = CKRecord(recordType: SleepWakeEvent.recordType)
        ckRecord["id"] = UUID().uuidString as CKRecordValue
        ckRecord["timestamp"] = Date() as CKRecordValue
        ckRecord["eventType"] = "invalid" as CKRecordValue
        ckRecord["createdAt"] = Date() as CKRecordValue
        #expect(throws: CloudKitRecordError.self) {
            try SleepWakeEvent(record: ckRecord)
        }
    }

    // MARK: - SwiftData Record Mapping

    @Test func recordBidirectionalMapping() {
        let event = SleepWakeEvent(
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            eventType: .wokeUp
        )
        let record = SleepWakeEventRecord(from: event)

        #expect(record.eventID == event.id)
        #expect(record.timestamp == event.timestamp)
        #expect(record.eventTypeRaw == "wokeUp")
        #expect(record.createdAt == event.createdAt)

        let restored = record.toStruct()
        #expect(restored != nil)
        #expect(restored?.id == event.id)
        #expect(restored?.timestamp == event.timestamp)
        #expect(restored?.eventType == .wokeUp)
    }

    @Test func recordWithInvalidTypeReturnsNil() {
        let record = SleepWakeEventRecord(
            eventID: UUID(),
            timestamp: .now,
            eventTypeRaw: "invalid",
            createdAt: .now
        )
        #expect(record.toStruct() == nil)
    }

    // MARK: - Comparable

    @Test func eventsOrderByTimestamp() {
        let earlier = SleepWakeEvent(
            timestamp: Date(timeIntervalSince1970: 1000),
            eventType: .wentToSleep
        )
        let later = SleepWakeEvent(
            timestamp: Date(timeIntervalSince1970: 2000),
            eventType: .wokeUp
        )
        #expect(earlier < later)
        #expect([later, earlier].sorted() == [earlier, later])
    }

    // MARK: - EventType

    @Test func eventTypeProperties() {
        #expect(EventType.wentToSleep.label == "Went to Sleep")
        #expect(EventType.wokeUp.label == "Woke Up")
        #expect(EventType.wentToSleep.opposite == .wokeUp)
        #expect(EventType.wokeUp.opposite == .wentToSleep)
        #expect(EventType.wentToSleep.isAsleep == true)
        #expect(EventType.wokeUp.isAsleep == false)
    }
}
