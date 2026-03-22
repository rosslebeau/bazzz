import CloudKit
@testable import Bazzz

final class MockCloudKitService: CloudKitServiceProtocol, @unchecked Sendable {
    var savedRecords: [CKRecord] = []
    var fetchResult: [CKRecord] = []
    var deletedRecordIDs: [CKRecord.ID] = []
    var shouldThrowOnSave = false
    var saveError: Error?

    func save(_ record: CKRecord) async throws -> CKRecord {
        if shouldThrowOnSave, let error = saveError {
            throw error
        }
        savedRecords.append(record)
        return record
    }

    func fetch(
        recordType: CKRecord.RecordType,
        predicate: NSPredicate,
        sortDescriptors: [NSSortDescriptor]
    ) async throws -> [CKRecord] {
        fetchResult
    }

    func delete(recordID: CKRecord.ID) async throws {
        deletedRecordIDs.append(recordID)
    }

    func resolveConflict(
        clientRecord: CKRecord,
        serverRecord: CKRecord
    ) async throws -> CKRecord {
        serverRecord
    }
}
