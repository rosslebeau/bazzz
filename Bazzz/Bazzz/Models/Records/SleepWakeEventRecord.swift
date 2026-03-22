import Foundation
import SwiftData

@Model
final class SleepWakeEventRecord {
    var eventID: UUID
    var timestamp: Date
    var eventTypeRaw: String
    var createdAt: Date
    var systemFields: Data?

    init(
        eventID: UUID,
        timestamp: Date,
        eventTypeRaw: String,
        createdAt: Date,
        systemFields: Data? = nil
    ) {
        self.eventID = eventID
        self.timestamp = timestamp
        self.eventTypeRaw = eventTypeRaw
        self.createdAt = createdAt
        self.systemFields = systemFields
    }

    convenience init(from event: SleepWakeEvent, systemFields: Data? = nil) {
        self.init(
            eventID: event.id,
            timestamp: event.timestamp,
            eventTypeRaw: event.eventType.rawValue,
            createdAt: event.createdAt,
            systemFields: systemFields
        )
    }

    func toStruct() -> SleepWakeEvent? {
        guard let eventType = EventType(rawValue: eventTypeRaw) else {
            return nil
        }
        return SleepWakeEvent(
            id: eventID,
            timestamp: timestamp,
            eventType: eventType,
            createdAt: createdAt
        )
    }

    func update(from event: SleepWakeEvent) {
        timestamp = event.timestamp
        eventTypeRaw = event.eventType.rawValue
        createdAt = event.createdAt
    }
}
