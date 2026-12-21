import AnglaisCore
import AppKit
import SwiftUI

enum Permission {
    static func ask() {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
    }

    static func open() {
        ask()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var monitors: [Any] = []
    private var dragStart = CGPoint.zero
    private var pendingRead: Task<Void, Never>?
    private var waking: Task<Void, Never>?
    private let live = LiveHighlighter()
    private lazy var watcher = FieldWatcher(onEdit: { [weak self] in self?.panels.hideIcon() }, onPause: { [weak self] in self?.fieldPaused() })
    private lazy var panels = PanelController(live: live) { [weak self] in self?.showSettings() }
    private let iconToggle = NSMenuItem(title: "", action: #selector(toggleIcon), keyEquivalent: "")
    private let blockItem = NSMenuItem(title: "", action: #selector(toggleBlocked), keyEquivalent: "")
    private let settingsItem = NSMenuItem(title: "", action: #selector(showSettings), keyEquivalent: ",")
    private let quitItem = NSMenuItem(title: "", action: #selector(NSApplication.terminate), keyEquivalent: "q")

    func applicationDidFinishLaunching(_ notification: Notification) {
        Settings.applyAppLanguage()
        buildMenus()
        if AXIsProcessTrusted() {
            startMonitoring()
        } else {
            Permission.ask()
            waitForPermission()
        }
        if !AXIsProcessTrusted() || KeyStore.read().isEmpty { showSettings() }
    }

    func applicationWillTerminate(_ notification: Notification) { SelectionReader.disableGeometry() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    private func waitForPermission() {
        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { timer in
            guard AXIsProcessTrusted() else { return }
            timer.invalidate()
            MainActor.assumeIsolated { self.startMonitoring() }
        }
    }

    // MARK: Selection

    private func startMonitoring() {
        func watch(_ mask: NSEvent.EventTypeMask, _ handler: @escaping (NSEvent) -> Void) {
            if let monitor = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handler) { monitors.append(monitor) }
        }
        watch([.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.dragStart = NSEvent.mouseLocation
            self?.dismiss()
        }
        watch(.leftMouseUp) { [weak self] event in
            guard let self else { return }
            let mouse = NSEvent.mouseLocation
            let dragged = hypot(mouse.x - dragStart.x, mouse.y - dragStart.y) > 4
            let selects = dragged || event.clickCount > 1 || event.modifierFlags.contains(.shift)
            if selects {
                read(from: dragStart, at: mouse, mayCopy: Self.isTextCursor)
            } else if event.modifierFlags.intersection([.command, .control, .option]).isEmpty, let hit = live.mark(at: mouse) {
                panels.showCard(for: hit.mark, at: hit.box)
            }
        }
        watch(.scrollWheel) { [weak self] _ in
            self?.panels.hideIcon()
            self?.live.scrolled()
        }
        watch(.keyDown) { [weak self] event in
            guard let self, !Clipboard.isOwn(event) else { return }
            if panels.isPopoverOpen {
                if event.keyCode == 53 { dismiss() } // Esc
                return
            }
            dismiss()
            let flags = event.modifierFlags
            let isArrow = (123...126).contains(event.keyCode)
            if (isArrow && flags.contains(.shift)) || (flags.contains(.command) && event.charactersIgnoringModifiers == "a") {
                read(from: nil, at: NSEvent.mouseLocation, mayCopy: false)
            } else {
                wake()
            }
        }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            MainActor.assumeIsolated {
                if app != .current, !BlockedApps.contains(app) { self?.prepare(app) }
                self?.dismiss()
                self?.live.stop()
            }
        }
        if let app = SelectionReader.frontmostApp { prepare(app) }
        watcher.start()
    }

    /// Gets the app ready on arrival, so nothing has to wait once the user is typing.
    private func prepare(_ app: NSRunningApplication) {
        SelectionReader.prepare(app)
        waking?.cancel()
        waking = nil
        watcher.reset()
        wake()
    }

    /// Does nothing when the app already reports its focused field.
    private func wake() {
        guard waking == nil, Settings.showsTypingIcon || Settings.highlightsWhileTyping,
              let app = SelectionReader.frontmostApp else { return }
        waking = Task {
            await SelectionReader.wake(app.processIdentifier)
            if !Task.isCancelled { waking = nil }
        }
    }

    private func dismiss() {
        pendingRead?.cancel()
        panels.closeAll()
    }

    private func read(from start: CGPoint?, at mouse: CGPoint, mayCopy: Bool) {
        guard Settings.showsIcon else { return }
        pendingRead?.cancel()
        pendingRead = Task {
            // Gives the app time to settle the selection, and collapses repeated keys into one read.
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled, let selection = SelectionReader.read(start: start, mouse: mouse, mayCopy: mayCopy) else { return }
            panels.showIcon(for: selection)
        }
    }

    private func fieldPaused() {
        guard !panels.isBusy, let field = SelectionReader.readField() else { return }
        if Settings.showsTypingIcon { panels.showIcon(for: field) }
        live.review(field)
    }

    /// Tells a text drag from a window or file drag in apps that hide their selection.
    private static var isTextCursor: Bool {
        guard let cursor = NSCursor.currentSystem else { return false }
        return cursor.hotSpot == NSCursor.iBeam.hotSpot && cursor.image.size == NSCursor.iBeam.image.size
    }

    // MARK: Menus and settings

    private func buildMenus() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Mark.image(size: 18, template: true)
        item.button?.setAccessibilityLabel("anglais")
        let menu = NSMenu()
        menu.delegate = self
        iconToggle.target = self
        menu.addItem(iconToggle)
        blockItem.target = self
        menu.addItem(blockItem)
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)
        item.menu = menu
        statusItem = item

        // Never visible, but ⌘V in the key field only works with an Edit menu.
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        edit.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        let main = NSMenu()
        main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        NSApp.mainMenu = main
    }

    func menuWillOpen(_ menu: NSMenu) {
        iconToggle.title = Phrase.iconOnSelect.text
        settingsItem.title = Phrase.settings.text + "…"
        quitItem.title = Phrase.quit.text
        iconToggle.state = Settings.showsIcon ? .on : .off
        let app = NSWorkspace.shared.frontmostApplication
        blockItem.representedObject = app?.bundleIdentifier
        blockItem.isHidden = app == nil || app == .current || app?.bundleIdentifier == nil
        blockItem.title = Phrase.blockIn.text(app?.localizedName ?? "")
        blockItem.state = app.map(BlockedApps.contains) == true ? .on : .off
    }

    @objc private func toggleIcon() {
        Settings.showsIcon.toggle()
        dismiss()
    }

    @objc private func toggleBlocked() {
        guard let id = blockItem.representedObject as? String else { return }
        if Settings.blockedApps.contains(id) {
            BlockedApps.remove(id)
            if let app = SelectionReader.frontmostApp { prepare(app) }
        } else {
            BlockedApps.add(id)
            waking?.cancel()
            waking = nil
            dismiss()
            live.stop()
        }
    }

    @objc private func showSettings() {
        settingsWindow?.close()
        let window = SettingsWindow.make(SettingsView(key: KeyStore.read()))
        window.center()
        settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
