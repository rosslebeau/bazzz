import CloudKit
import Foundation

struct SleepWakeEvent: Sendable, Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let eventType: EventType
    let createdAt: Date

    init(
        id: UUID = UUID(),
        timestamp: Date = .now,
        eventType: EventType,
        createdAt: Date = .now
    ) {
        self.id = id
        self.timestamp = timestamp
        self.eventType = eventType
        self.createdAt = createdAt
    }
}

extension SleepWakeEvent: CloudKitRecordable {
    static let recordType: CKRecord.RecordType = "SleepWakeEvent"

    init(record: CKRecord) throws {
        guard let idString = record["id"] as? String,
              let id = UUID(uuidString: idString) else {
            throw CloudKitRecordError.missingField("id")
        }
        guard let timestamp = record["timestamp"] as? Date else {
            throw CloudKitRecordError.missingField("timestamp")
        }
        guard let eventTypeRaw = record["eventType"] as? String else {
            throw CloudKitRecordError.missingField("eventType")
        }
        guard let eventType = EventType(rawValue: eventTypeRaw) else {
            throw CloudKitRecordError.invalidEnumValue(
                field: "eventType",
                value: eventTypeRaw
            )
        }
        guard let createdAt = record["createdAt"] as? Date else {
            throw CloudKitRecordError.missingField("createdAt")
        }
        self.id = id
        self.timestamp = timestamp
        self.eventType = eventType
        self.createdAt = createdAt
    }

    func toCKRecord(systemFields: Data?) -> CKRecord {
        let record: CKRecord
        if let systemFields,
           let restored = CKRecord.fromArchivedSystemFields(systemFields) {
            record = restored
        } else {
            let recordID = CKRecord.ID(recordName: id.uuidString)
            record = CKRecord(recordType: Self.recordType, recordID: recordID)
        }
        record["id"] = id.uuidString as CKRecordValue
        record["timestamp"] = timestamp as CKRecordValue
        record["eventType"] = eventType.rawValue as CKRecordValue
        record["createdAt"] = createdAt as CKRecordValue
        return record
    }
}

extension SleepWakeEvent: Comparable {
    static func < (lhs: SleepWakeEvent, rhs: SleepWakeEvent) -> Bool {
        lhs.timestamp < rhs.timestamp
    }
}
