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
    private lazy var panels = PanelController(live: live) { [weak self] in self?.showSettings() }
    private let iconToggle = NSMenuItem(title: "", action: #selector(toggleIcon), keyEquivalent: "")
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
            } else if Self.isTyping(event) {
                readFieldAfterPause()
                live.typed()
            }
        }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            MainActor.assumeIsolated {
                if app != .current { self?.prepare(app) }
                self?.dismiss()
                self?.live.stop()
            }
        }
        if let app = NSWorkspace.shared.frontmostApplication, app != .current { prepare(app) }
    }

    /// Gets the app ready on arrival, so nothing has to wait once the user is typing.
    private func prepare(_ app: NSRunningApplication) {
        SelectionReader.prepare(app)
        waking?.cancel()
        guard Settings.showsTypingIcon || Settings.highlightsWhileTyping else { return }
        waking = Task { await SelectionReader.wake(app.processIdentifier) }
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

    private func readFieldAfterPause() {
        guard Settings.showsTypingIcon else { return }
        pendingRead = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, let field = await SelectionReader.readFieldWhenReady(), !Task.isCancelled else { return }
            panels.showIcon(for: field)
        }
    }

    /// Return is left out: in a chat it sends the message, and there is nothing left to review.
    private static func isTyping(_ event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) { return event.charactersIgnoringModifiers == "v" }
        let others: Set<UInt16> = [36, 76, 48, 53] // Return, Enter, Tab, Esc
        return !event.modifierFlags.contains(.control) && !others.contains(event.keyCode)
            && !(event.specialKey.map { [.upArrow, .downArrow, .leftArrow, .rightArrow, .home, .end, .pageUp, .pageDown].contains($0) } ?? false)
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
    }

    @objc private func toggleIcon() {
        Settings.showsIcon.toggle()
        dismiss()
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
