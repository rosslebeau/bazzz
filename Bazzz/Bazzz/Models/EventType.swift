import Foundation

enum EventType: String, Sendable, Codable, CaseIterable {
    case wentToSleep
    case wokeUp

    var label: String {
        switch self {
        case .wentToSleep: "Went to Sleep"
        case .wokeUp: "Woke Up"
        }
    }

    var opposite: EventType {
        switch self {
        case .wentToSleep: .wokeUp
        case .wokeUp: .wentToSleep
        }
    }

    var isAsleep: Bool {
        self == .wentToSleep
    }
}
