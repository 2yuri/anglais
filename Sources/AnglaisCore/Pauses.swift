import Foundation

/// Times when anglais is off, everywhere or in one app.
public struct Pauses: Codable, Equatable, Sendable {
    public static let length: TimeInterval = 30 * 60

    private var everywhere: Date?
    /// By bundle identifier.
    private var apps: [String: Date] = [:]

    public init() {}

    /// Until when it is off for `app`, or everywhere when `app` is nil. Nil when it is on.
    public func end(for app: String? = nil, at now: Date = .now) -> Date? {
        [everywhere, app.flatMap { apps[$0] }].compactMap { $0 }.filter { $0 > now }.max()
    }

    public mutating func pause(_ app: String? = nil, at now: Date = .now) {
        apps = apps.filter { $0.value > now }
        if let app { apps[app] = now + Self.length } else { everywhere = now + Self.length }
    }

    /// Turns `app` back on, which also takes ending a pause everywhere.
    public mutating func resume(_ app: String? = nil) {
        everywhere = nil
        if let app { apps[app] = nil }
    }
}
