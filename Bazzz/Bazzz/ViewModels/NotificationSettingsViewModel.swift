import CloudKit
import Foundation
import Observation
import OSLog
import SwiftData

@MainActor
@Observable
final class NotificationSettingsViewModel {
    private let modelContext: ModelContext
    private let cloudKitService: any CloudKitServiceProtocol

    private(set) var rules: [NotificationRule] = []
    private(set) var settings: NotificationSettings = NotificationSettings()

    init(
        modelContext: ModelContext,
        cloudKitService: any CloudKitServiceProtocol
    ) {
        self.modelContext = modelContext
        self.cloudKitService = cloudKitService
        reload()
    }

    // MARK: - Rule CRUD

    func addRule(
        monitoredState: MonitoredState,
        durationThreshold: TimeInterval
    ) async {
        let rule = NotificationRule(
            monitoredState: monitoredState,
            durationThreshold: durationThreshold
        )
        let record = NotificationRuleRecord(from: rule)
        modelContext.insert(record)
        try? modelContext.save()
        reload()

        Task {
            let ckRecord = rule.toCKRecord(systemFields: nil)
            let saved = try? await cloudKitService.save(ckRecord)
            if let saved {
                record.systemFields = saved.archivedSystemFields
                try? modelContext.save()
            }
        }
    }

    func toggleRule(id: UUID) async {
        let targetID = id
        let descriptor = FetchDescriptor<NotificationRuleRecord>(
            predicate: #Predicate { $0.ruleID == targetID }
        )
        guard let record = try? modelContext.fetch(descriptor).first else {
            return
        }
        record.isEnabled.toggle()
        try? modelContext.save()
        reload()

        if let rule = record.toStruct() {
            Task {
                let ckRecord = rule.toCKRecord(
                    systemFields: record.systemFields
                )
                let saved = try? await cloudKitService.save(ckRecord)
                if let saved {
                    record.systemFields = saved.archivedSystemFields
                    try? modelContext.save()
                }
            }
        }
    }

    func deleteRule(id: UUID) async {
        let targetID = id
        let descriptor = FetchDescriptor<NotificationRuleRecord>(
            predicate: #Predicate { $0.ruleID == targetID }
        )
        guard let record = try? modelContext.fetch(descriptor).first else {
            return
        }
        let recordName = id.uuidString
        modelContext.delete(record)
        try? modelContext.save()
        reload()

        Task {
            let ckRecordID = CKRecord.ID(recordName: recordName)
            try? await cloudKitService.delete(recordID: ckRecordID)
        }
    }

    // MARK: - Settings

    func updateSnoozeInterval(_ interval: TimeInterval) async {
        let updated = NotificationSettings(
            defaultSnoozeInterval: interval
        )
        let descriptor = FetchDescriptor<NotificationSettingsRecord>()
        if let existing = try? modelContext.fetch(descriptor).first {
            existing.update(from: updated)
        } else {
            let record = NotificationSettingsRecord(from: updated)
            modelContext.insert(record)
        }
        try? modelContext.save()
        reload()

        Task {
            let settingsDescriptor =
                FetchDescriptor<NotificationSettingsRecord>()
            let systemFields =
                try? modelContext.fetch(settingsDescriptor).first?
                    .systemFields
            let ckRecord = updated.toCKRecord(systemFields: systemFields)
            let saved = try? await cloudKitService.save(ckRecord)
            if let saved,
               let record = try? modelContext.fetch(settingsDescriptor).first
            {
                record.systemFields = saved.archivedSystemFields
                try? modelContext.save()
            }
        }
    }

    // MARK: - Sync

    func fetchFromCloudKit() async {
        // Fetch rules
        if let ckRules = try? await cloudKitService.fetch(
            recordType: NotificationRule.recordType,
            predicate: NSPredicate(value: true),
            sortDescriptors: []
        ) {
            for ckRecord in ckRules {
                guard let rule = try? NotificationRule(record: ckRecord)
                else { continue }
                let ruleID = rule.id
                let descriptor = FetchDescriptor<NotificationRuleRecord>(
                    predicate: #Predicate { r in r.ruleID == ruleID }
                )
                if let existing = try? modelContext.fetch(descriptor).first {
                    existing.update(from: rule)
                    existing.systemFields = ckRecord.archivedSystemFields
                } else {
                    let newRecord = NotificationRuleRecord(
                        from: rule,
                        systemFields: ckRecord.archivedSystemFields
                    )
                    modelContext.insert(newRecord)
                }
            }
        }

        // Fetch settings
        if let ckSettings = try? await cloudKitService.fetch(
            recordType: NotificationSettings.recordType,
            predicate: NSPredicate(value: true),
            sortDescriptors: []
        ) {
            if let ckRecord = ckSettings.first,
               let settings = try? NotificationSettings(record: ckRecord)
            {
                let descriptor = FetchDescriptor<NotificationSettingsRecord>()
                if let existing = try? modelContext.fetch(descriptor).first {
                    existing.update(from: settings)
                    existing.systemFields = ckRecord.archivedSystemFields
                } else {
                    let newRecord = NotificationSettingsRecord(
                        from: settings,
                        systemFields: ckRecord.archivedSystemFields
                    )
                    modelContext.insert(newRecord)
                }
            }
        }

        try? modelContext.save()
        reload()
    }

    // MARK: - Private

    private func reload() {
        let rulesDescriptor = FetchDescriptor<NotificationRuleRecord>()
        let ruleRecords = (try? modelContext.fetch(rulesDescriptor)) ?? []
        rules = ruleRecords.compactMap { $0.toStruct() }

        let settingsDescriptor = FetchDescriptor<NotificationSettingsRecord>()
        let settingsRecords =
            (try? modelContext.fetch(settingsDescriptor)) ?? []
        settings =
            settingsRecords.first?.toStruct() ?? NotificationSettings()
    }
}
