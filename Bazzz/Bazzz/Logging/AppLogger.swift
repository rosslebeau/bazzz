import OSLog

enum AppLogger: Sendable {
    static let subsystem = "com.bazzz.app"

    static let cloudkit = Logger(subsystem: subsystem, category: "cloudkit")
    static let notifications = Logger(subsystem: subsystem, category: "notifications")
    static let timeline = Logger(subsystem: subsystem, category: "timeline")
    static let sync = Logger(subsystem: subsystem, category: "sync")
    static let events = Logger(subsystem: subsystem, category: "events")
}
