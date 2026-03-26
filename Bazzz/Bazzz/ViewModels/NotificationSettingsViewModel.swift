import Foundation
import Observation
import OSLog
import SwiftData

@MainActor
@Observable
final class NotificationSettingsViewModel {
    private let modelContext: ModelContext

    private(set) var rules: [NotificationRule] = []
    private(set) var settings: NotificationSettings = NotificationSettings()

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        reload()
    }

    // MARK: - Rule CRUD

    func addRule(
        monitoredState: MonitoredState,
        durationThreshold: TimeInterval
    ) {
        let rule = NotificationRule(
            monitoredState: monitoredState,
            durationThreshold: durationThreshold
        )
        let record = NotificationRuleRecord(from: rule)
        modelContext.insert(record)
        try? modelContext.save()
        reload()
    }

    func toggleRule(id: UUID) {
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
    }

    func deleteRule(id: UUID) {
        let targetID = id
        let descriptor = FetchDescriptor<NotificationRuleRecord>(
            predicate: #Predicate { $0.ruleID == targetID }
        )
        guard let record = try? modelContext.fetch(descriptor).first else {
            return
        }
        modelContext.delete(record)
        try? modelContext.save()
        reload()
    }

    // MARK: - Settings

    func updateSnoozeInterval(_ interval: TimeInterval) {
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
