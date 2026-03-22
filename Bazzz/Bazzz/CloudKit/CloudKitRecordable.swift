import CloudKit

protocol CloudKitRecordable: Sendable {
    static var recordType: CKRecord.RecordType { get }

    init(record: CKRecord) throws

    func toCKRecord(systemFields: Data?) -> CKRecord
}

enum CloudKitRecordError: Error, Sendable {
    case missingField(String)
    case invalidFieldType(field: String, expected: String)
    case invalidEnumValue(field: String, value: String)
}
