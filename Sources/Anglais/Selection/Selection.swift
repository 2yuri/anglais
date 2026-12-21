import AnglaisCore
import AppKit
import ApplicationServices

/// Text to work on in another app: a selection, or everything typed in a field.
/// `text` is nil when that app does not expose it, so it has to be copied on click.
struct Selection {
    let pid: pid_t
    let element: AXUIElement?
    let text: String?
    let range: CFRange?
    let canReplace: Bool
    let placement: Placement
    var isWholeField = false
}

/// Finds out what is selected or typed in the frontmost app, and whether it can be changed.
@MainActor
enum SelectionReader {
    /// Pasting into a terminal types at the prompt and can run commands, so these are copy-only.
    private static let terminals: Set<String> = [
        "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable",
        "net.kovidgoyal.kitty", "org.alacritty", "com.github.wez.wezterm", "co.zeit.hyper",
    ]
    /// Where an icon after every pause would only get in the way.
    private static let codeEditors = ["com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "com.jetbrains.", "dev.zed.Zed", "com.sublimetext."]
    private static var prepared: Set<pid_t> = []

    /// The app in use, unless it is this one or one where the user turned it off. Everything that reads goes through here.
    static var frontmostApp: NSRunningApplication? {
        guard let app = NSWorkspace.shared.frontmostApplication, app != .current, !BlockedApps.isOff(app) else { return nil }
        return app
    }

    /// Some apps with a browser inside build their accessibility tree only when asked.
    static func prepare(_ app: NSRunningApplication) {
        guard prepared.insert(app.processIdentifier).inserted else { return }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.25)
        AXUIElementSetAttributeValue(element, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    /// `mayCopy`: the gesture looked like a text selection, so offer the icon even if the app hides its text.
    /// `start` is where the drag began; nil for keyboard selections.
    static func read(start: CGPoint?, mouse: CGPoint, mayCopy: Bool) -> Selection? {
        guard let app = frontmostApp else { return nil }
        let pid = app.processIdentifier
        let isTerminal = terminals.contains(app.bundleIdentifier ?? "")
        let root = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(root, 0.25)
        let element = focusedElement(root)
        if let element, isSecure(element) { return nil }

        let selected = element.flatMap(selectedText)
        let focused = element.map { describe($0, selectedLength: selected?.utf16.count) }
        let underPointer = start.flatMap { self.element(at: $0, in: root) }.map { describe($0) }
        let isWebTerminal = element.map(self.isWebTerminal) ?? false
        let canReplace = !isTerminal && !isWebTerminal && TextField.canReplaceSelection(focused: focused, underPointer: underPointer)
        Log.selection.notice("select app=\(app.bundleIdentifier ?? "?", privacy: .public) focused=\(focused?.summary ?? "none", privacy: .public) pointer=\(underPointer?.summary ?? "none", privacy: .public) terminal=\(isTerminal || isWebTerminal) canReplace=\(canReplace)")
        guard let element, let text = selected, !text.isEmpty else {
            guard mayCopy else { return nil }
            return Selection(pid: pid, element: nil, text: nil, range: nil, canReplace: canReplace, placement: Placement(bounds: nil, start: start, end: mouse))
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let range = selectedRange(element)
        return Selection(
            pid: pid, element: element, text: text, range: range,
            canReplace: canReplace,
            placement: Placement(bounds: range.flatMap { bounds(of: $0, in: element) }, start: start, end: mouse)
        )
    }

    /// A quick look at the focused field, cheap enough to repeat. Whether it is one to help with is for `readField`.
    static func focusedText() -> (element: AXUIElement, text: String)? {
        guard let app = frontmostApp, !isLeftAlone(app) else { return nil }
        let root = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.25)
        guard let element = focusedElement(root), !isSecure(element),
              copy(element, kAXNumberOfCharactersAttribute) as? Int ?? 0 <= OpenAIClient.maxCharacters,
              let text = value(element) else { return nil }
        return (element, text)
    }

    private static func isLeftAlone(_ app: NSRunningApplication) -> Bool {
        let id = app.bundleIdentifier ?? ""
        return terminals.contains(id) || codeEditors.contains(where: id.hasPrefix)
    }

    /// Everything typed in the focused field, for the icon that shows up when typing stops.
    static func readField() -> Selection? {
        guard let app = frontmostApp else { return nil }
        let id = app.bundleIdentifier ?? ""
        guard !isLeftAlone(app) else { return nil }
        let root = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.25)

        func skip(_ reason: String) -> Selection? {
            Log.selection.notice("field skipped app=\(id, privacy: .public) reason=\(reason, privacy: .public)")
            return nil
        }
        guard let element = focusedElement(root) else { return skip("no focus") }
        guard !isSecure(element), !isWebTerminal(element), copy(element, kAXSubroleAttribute) as? String != kAXSearchFieldSubrole else { return skip("password, terminal or search") }
        let selectedLength = selectedText(element)?.utf16.count
        let kind = describe(element, selectedLength: selectedLength)
        guard kind.acceptsTyping else { return skip("read-only \(kind.summary)") }
        guard selectedLength ?? 0 == 0 else { return skip("has a selection") }
        guard copy(element, kAXNumberOfCharactersAttribute) as? Int ?? 0 <= OpenAIClient.maxCharacters else { return skip("too long") }
        guard let text = value(element) else { return skip("no value \(kind.summary)") }
        guard TextField.isWorthReviewing(text, isForWriting: kind.isForWriting), text != copy(element, kAXPlaceholderValueAttribute) as? String else { return skip("short, \(text.count) characters") }
        guard let field = frame(of: element) else { return skip("no frame") }
        Log.selection.notice("field ok app=\(id, privacy: .public) \(kind.summary, privacy: .public) characters=\(text.count)")

        let whole = text as NSString
        let last = whole.rangeOfCharacter(from: .whitespacesAndNewlines.inverted, options: .backwards)
        let end = bounds(of: CFRange(location: last.location, length: last.length), in: element)
            ?? lastTextBox(in: element).map { CGRect(x: $0.maxX, y: $0.minY, width: 0, height: min($0.height, 18)) }
        return Selection(
            pid: app.processIdentifier, element: element, text: text, range: CFRange(location: 0, length: whole.length),
            canReplace: true, placement: Placement(field: field, textEnd: end), isWholeField: true
        )
    }

    /// True once another app or another field has taken over.
    static func isTypingElsewhere(than element: AXUIElement, pid: pid_t) -> Bool {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return true }
        guard let focused = focusedElement(AXUIElementCreateApplication(pid)) else { return false }
        return !CFEqual(focused, element) && describe(focused).acceptsTyping
    }

    static func describe(_ element: AXUIElement, selectedLength: Int? = nil) -> TextField {
        TextField(
            role: copy(element, kAXRoleAttribute) as? String ?? "",
            isWritable: isSettable(element, kAXValueAttribute) || isSettable(element, kAXSelectedTextAttribute),
            isInsideEditor: copy(element, "AXEditableAncestor") != nil,
            selectedLength: selectedLength
        )
    }

    private static func isSecure(_ element: AXUIElement) -> Bool {
        copy(element, kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole
    }

    /// The class prefix of xterm.js, the terminal used inside many web and desktop apps.
    private static func isWebTerminal(_ element: AXUIElement) -> Bool {
        (copy(element, "AXDOMClassList") as? [String] ?? []).contains { $0.hasPrefix("xterm") }
    }
}
