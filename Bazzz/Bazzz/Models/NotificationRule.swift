import CloudKit
import Foundation

enum MonitoredState: String, Sendable, Codable, CaseIterable {
    case awake
    case asleep

    var label: String {
        switch self {
        case .awake: "Awake"
        case .asleep: "Asleep"
        }
    }
}

struct NotificationRule: Sendable, Identifiable, Equatable {
    let id: UUID
    var monitoredState: MonitoredState
    var durationThreshold: TimeInterval
    var isEnabled: Bool

    init(
        id: UUID = UUID(),
        monitoredState: MonitoredState,
        durationThreshold: TimeInterval,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.monitoredState = monitoredState
        self.durationThreshold = durationThreshold
        self.isEnabled = isEnabled
    }

    var formattedThreshold: String {
        let totalMinutes = Int(durationThreshold) / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}

extension NotificationRule: CloudKitRecordable {
    static let recordType: CKRecord.RecordType = "NotificationRule"

    init(record: CKRecord) throws {
        guard let idString = record["id"] as? String,
              let id = UUID(uuidString: idString) else {
            throw CloudKitRecordError.missingField("id")
        }
        guard let stateRaw = record["monitoredState"] as? String else {
            throw CloudKitRecordError.missingField("monitoredState")
        }
        guard let state = MonitoredState(rawValue: stateRaw) else {
            throw CloudKitRecordError.invalidEnumValue(
                field: "monitoredState",
                value: stateRaw
            )
        }
        guard let threshold = record["durationThreshold"] as? Double else {
            throw CloudKitRecordError.missingField("durationThreshold")
        }
        guard let enabled = record["isEnabled"] as? Int64 else {
            throw CloudKitRecordError.missingField("isEnabled")
        }
        self.id = id
        self.monitoredState = state
        self.durationThreshold = threshold
        self.isEnabled = enabled == 1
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
        record["monitoredState"] = monitoredState.rawValue as CKRecordValue
        record["durationThreshold"] = durationThreshold as CKRecordValue
        record["isEnabled"] = (isEnabled ? 1 : 0) as CKRecordValue
        return record
    }
}
