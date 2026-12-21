import AppKit
import UniformTypeIdentifiers

/// Apps where the user does not want anglais: nothing shows up there and nothing is read.
@MainActor
enum BlockedApps {
    struct App: Identifiable {
        let id: String
        let name: String
        let icon: NSImage

        init(id: String) {
            self.id = id
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            name = url.map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? id
            icon = url.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSWorkspace.shared.icon(for: .application)
        }
    }

    static func contains(_ app: NSRunningApplication) -> Bool {
        app.bundleIdentifier.map(Settings.blockedApps.contains) ?? false
    }

    /// Blocked for good, or off for a while.
    static func isOff(_ app: NSRunningApplication) -> Bool {
        contains(app) || Settings.pauses.end(for: app.bundleIdentifier) != nil
    }

    static func add(_ id: String) {
        guard !Settings.blockedApps.contains(id), id != Bundle.main.bundleIdentifier else { return }
        Settings.blockedApps.append(id)
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: id) {
            SelectionReader.disableGeometry(for: app.processIdentifier)
        }
    }

    static func remove(_ id: String) { Settings.blockedApps.removeAll { $0 == id } }

    /// Open apps that can still be added, by name.
    static func candidates() -> [App] {
        let ids = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0 != .current && !contains($0) }
            .compactMap(\.bundleIdentifier)
        return Set(ids).map(App.init).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Lets the user pick one that is not open.
    static func choose() -> String? {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return Bundle(url: url)?.bundleIdentifier
    }
}
