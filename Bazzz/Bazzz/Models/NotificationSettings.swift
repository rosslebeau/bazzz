import CloudKit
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

extension NotificationSettings: CloudKitRecordable {
    static let recordType: CKRecord.RecordType = "NotificationSettings"

    init(record: CKRecord) throws {
        guard let id = record["id"] as? String else {
            throw CloudKitRecordError.missingField("id")
        }
        guard let interval = record["defaultSnoozeInterval"] as? Double else {
            throw CloudKitRecordError.missingField("defaultSnoozeInterval")
        }
        self.id = id
        self.defaultSnoozeInterval = interval
    }

    func toCKRecord(systemFields: Data?) -> CKRecord {
        let record: CKRecord
        if let systemFields,
           let restored = CKRecord.fromArchivedSystemFields(systemFields) {
            record = restored
        } else {
            let recordID = CKRecord.ID(recordName: id)
            record = CKRecord(recordType: Self.recordType, recordID: recordID)
        }
        record["id"] = id as CKRecordValue
        record["defaultSnoozeInterval"] = defaultSnoozeInterval as CKRecordValue
        return record
    }
}
