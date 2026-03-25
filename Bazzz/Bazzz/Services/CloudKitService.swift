import CloudKit
import OSLog

actor CloudKitService: CloudKitServiceProtocol {
    private let containerIdentifier: String
    private var _database: CKDatabase?

    private var database: CKDatabase {
        get throws {
            if let db = _database { return db }
            let container = CKContainer(identifier: containerIdentifier)
            let db = container.publicCloudDatabase
            _database = db
            return db
        }
    }

    init(containerIdentifier: String = "iCloud.com.bazzz.app") {
        self.containerIdentifier = containerIdentifier
    }

    func save(_ record: CKRecord) async throws -> CKRecord {
        let start = ContinuousClock.now
        let db = try database
        do {
            let saved = try await db.save(record)
            let duration = ContinuousClock.now - start
            AppLogger.cloudkit.notice(
                "Saved \(record.recordType) in \(duration)"
            )
            return saved
        } catch let error as CKError where error.code == .serverRecordChanged {
            let duration = ContinuousClock.now - start
            AppLogger.cloudkit.notice(
                "Conflict saving \(record.recordType) after \(duration)"
            )
            guard let serverRecord = error.serverRecord else {
                throw error
            }
            return try await resolveConflict(
                clientRecord: record,
                serverRecord: serverRecord
            )
        } catch {
            AppLogger.cloudkit.error(
                "Failed to save \(record.recordType): \(error.localizedDescription)"
            )
            throw error
        }
    }

    func fetch(
        recordType: CKRecord.RecordType,
        predicate: NSPredicate,
        sortDescriptors: [NSSortDescriptor]
    ) async throws -> [CKRecord] {
        let start = ContinuousClock.now
        let db = try database
        let query = CKQuery(recordType: recordType, predicate: predicate)
        query.sortDescriptors = sortDescriptors
        var allRecords: [CKRecord] = []
        var cursor: CKQueryOperation.Cursor?
        let (initialResults, initialCursor) = try await db.records(
            matching: query
        )
        for (_, result) in initialResults {
            if case .success(let record) = result {
                allRecords.append(record)
            }
        }
        cursor = initialCursor
        while let activeCursor = cursor {
            let (moreResults, nextCursor) = try await db.records(
                continuingMatchFrom: activeCursor
            )
            for (_, result) in moreResults {
                if case .success(let record) = result {
                    allRecords.append(record)
                }
            }
            cursor = nextCursor
        }
        let duration = ContinuousClock.now - start
        AppLogger.cloudkit.notice(
            "Fetched \(allRecords.count) \(recordType) records in \(duration)"
        )
        return allRecords
    }

    func delete(recordID: CKRecord.ID) async throws {
        let start = ContinuousClock.now
        let db = try database
        try await db.deleteRecord(withID: recordID)
        let duration = ContinuousClock.now - start
        AppLogger.cloudkit.info(
            "Deleted record \(recordID.recordName) in \(duration)"
        )
    }

    func resolveConflict(
        clientRecord: CKRecord,
        serverRecord: CKRecord
    ) async throws -> CKRecord {
        let db = try database
        let clientTimestamp = clientRecord["timestamp"] as? Date
            ?? clientRecord["createdAt"] as? Date
            ?? .distantPast
        let serverTimestamp = serverRecord["timestamp"] as? Date
            ?? serverRecord["createdAt"] as? Date
            ?? .distantPast

        if clientTimestamp > serverTimestamp {
            AppLogger.cloudkit.notice(
                "Conflict resolved: client wins (client=\(clientTimestamp), server=\(serverTimestamp))"
            )
            for key in clientRecord.allKeys() {
                serverRecord[key] = clientRecord[key]
            }
        } else {
            AppLogger.cloudkit.notice(
                "Conflict resolved: server wins (client=\(clientTimestamp), server=\(serverTimestamp))"
            )
        }

        do {
            return try await db.save(serverRecord)
        } catch {
            AppLogger.cloudkit.error(
                "Conflict resolution save failed: \(error.localizedDescription)"
            )
            throw error
        }
    }
}
