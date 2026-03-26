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
