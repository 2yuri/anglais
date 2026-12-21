import OSLog

/// Decisions and timings, never the user's text.
/// Read with: log show --predicate 'subsystem == "com.yurimiguel.anglais"' --last 1h
enum Log {
    static let selection = Logger(subsystem: "com.yurimiguel.anglais", category: "selection")
    static let live = Logger(subsystem: "com.yurimiguel.anglais", category: "live")
}
