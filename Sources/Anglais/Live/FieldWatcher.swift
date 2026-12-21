import AnglaisCore
import AppKit

/// Notices when the text of the focused field settles, however it got there: typed, dictated, pasted or
/// already waiting. Watching the keyboard alone would miss most of those.
@MainActor
final class FieldWatcher {
    private static let interval = 0.25
    /// How many quiet checks make a pause.
    private static let pause = 2

    private let onPause: () -> Void
    private let onEdit: () -> Void
    private var clock: Timer?
    private var element: AXUIElement?
    private var text = ""
    private var quietChecks = 0

    init(onEdit: @escaping () -> Void, onPause: @escaping () -> Void) {
        self.onEdit = onEdit
        self.onPause = onPause
    }

    func start() {
        let clock = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.check() } }
        clock.tolerance = 0.05
        RunLoop.main.add(clock, forMode: .common)
        self.clock = clock
    }

    /// Treats the next field as a new one, even if it is the same.
    func reset() { element = nil }

    private func check() {
        guard Settings.showsTypingIcon || Settings.highlightsWhileTyping, let now = SelectionReader.focusedText() else { return reset() }
        if let element, CFEqual(element, now.element) {
            if now.text != text {
                text = now.text
                quietChecks = 0
                onEdit()
                return
            }
        } else {
            element = now.element
            text = now.text
            quietChecks = 0
            return
        }
        guard quietChecks < Self.pause else { return }
        quietChecks += 1
        if quietChecks == Self.pause { onPause() }
    }
}
