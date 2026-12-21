import AnglaisCore
import AppKit

/// Ways to turn anglais off, for the menu bar and for a right click on the floating icon.
@MainActor
enum OffMenu {
    /// `onChange` runs after something was turned off or on.
    static func items(for app: NSRunningApplication?, onChange: @escaping () -> Void) -> [NSMenuItem] {
        func item(_ title: String, isOn: Bool = false, _ change: @escaping () -> Void) -> NSMenuItem {
            let item = ActionItem(title) {
                change()
                onChange()
            }
            item.state = isOn ? .on : .off
            return item
        }
        let app = app == .current ? nil : app
        let id = app?.bundleIdentifier, name = app?.localizedName ?? ""

        var items: [NSMenuItem] = []
        if let end = Settings.pauses.end(for: id) {
            let time = end.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: Phrase.language)))
            let status = NSMenuItem(title: Phrase.offUntil.text(time), action: nil, keyEquivalent: "")
            status.isEnabled = false
            items = [status, item(Phrase.turnOn.text) { Settings.pauses.resume(id) }, .separator()]
        }
        items.append(item(Phrase.offForAWhile.text) { Settings.pauses.pause() })
        if let id {
            let isBlocked = Settings.blockedApps.contains(id)
            items.append(.separator())
            if !isBlocked { items.append(item(Phrase.offInAppForAWhile.text(name)) { Settings.pauses.pause(id) }) }
            items.append(item(Phrase.blockIn.text(name), isOn: isBlocked) { isBlocked ? BlockedApps.remove(id) : BlockedApps.add(id) })
        }
        return items
    }
}

/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, key: String = "", run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(runAction), keyEquivalent: key)
        target = self
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func runAction() { run() }
}
