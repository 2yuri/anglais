import AppKit
import ApplicationServices

/// Getting apps to report what is on screen.
extension SelectionReader {
    /// Browsers, and the many apps built on one, keep web content out of accessibility until an assistive app
    /// asks for it, and then take about two seconds. Until that happens the focused field is unknown.
    /// True when there is a focused element to work with.
    @discardableResult
    static func wake(_ pid: pid_t) async -> Bool {
        let root = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(root, 0.25)
        if focusedElement(root) != nil { return true }
        let start = ContinuousClock.now
        enableGeometry(for: pid)
        for _ in 0..<40 {
            guard !Task.isCancelled, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return false }
            touchContent(of: root)
            if focusedElement(root) != nil {
                Log.selection.notice("woke pid=\(pid) after=\(String(describing: ContinuousClock.now - start), privacy: .public)")
                return true
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        Log.selection.notice("did not wake pid=\(pid)")
        return false
    }

    /// Some apps with a browser inside also need something to look at what is in the window.
    private static func touchContent(of root: AXUIElement) {
        guard let window = copy(root, kAXFocusedWindowAttribute), CFGetTypeID(window) == AXUIElementGetTypeID(),
              let frame = frame(of: window as! AXUIElement) else { return }
        _ = element(at: CGPoint(x: frame.midX, y: frame.midY), in: root)
    }

    private static var withGeometry: Set<pid_t> = []

    /// This is how assistive apps introduce themselves. Browsers then also report where each character is.
    static func enableGeometry(for pid: pid_t) {
        guard withGeometry.insert(pid).inserted else { return }
        AXUIElementSetAttributeValue(AXUIElementCreateApplication(pid), "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
    }

    static func disableGeometryIfUnused() {
        if !Settings.showsTypingIcon, !Settings.highlightsWhileTyping { disableGeometry() }
    }

    static func disableGeometry(for pid: pid_t) {
        guard withGeometry.remove(pid) != nil else { return }
        AXUIElementSetAttributeValue(AXUIElementCreateApplication(pid), "AXEnhancedUserInterface" as CFString, kCFBooleanFalse)
    }

    static func disableGeometry() {
        withGeometry.forEach(disableGeometry(for:))
    }
}
