import AppKit

/// Copies from and pastes into the frontmost app, leaving the user's clipboard as it was.
@MainActor
enum Clipboard {
    /// Marks our own ⌘C and ⌘V, so the keyboard monitor does not take them for the user typing.
    private static let signature: Int64 = 0x616E676C

    static func isOwn(_ event: NSEvent) -> Bool {
        event.cgEvent?.getIntegerValueField(.eventSourceUserData) == signature
    }

    static func set(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    static func copySelection() async -> String? {
        let board = NSPasteboard.general
        let saved = snapshot(board)
        let before = board.changeCount
        press(8) // C
        for _ in 0..<25 {
            try? await Task.sleep(for: .milliseconds(20))
            guard board.changeCount != before else { continue }
            let text = board.string(forType: .string)
            restore(saved, to: board)
            return text
        }
        return nil
    }

    /// Lends the clipboard to a series of pastes, then puts the user's content back.
    static func borrow<Result>(_ work: (_ paste: (String) -> Void) async -> Result) async -> Result {
        let board = NSPasteboard.general
        let saved = snapshot(board)
        var mine = board.changeCount
        let result = await work { text in
            let item = NSPasteboardItem()
            item.setString(text, forType: .string)
            // Asks clipboard managers not to keep it.
            item.setString("", forType: .init("org.nspasteboard.TransientType"))
            board.clearContents()
            board.writeObjects([item])
            mine = board.changeCount
            press(9) // V
        }
        Task {
            // The target reads the clipboard on its own time; putting it back too soon would paste the old content.
            try? await Task.sleep(for: .milliseconds(700))
            if board.changeCount == mine { restore(saved, to: board) }
        }
        return result
    }

    static func press(_ key: CGKeyCode, _ flags: CGEventFlags = .maskCommand) {
        let source = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.setIntegerValueField(.eventSourceUserData, value: signature)
            event?.post(tap: .cgSessionEventTap)
        }
    }

    private static func snapshot(_ board: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        (board.pasteboardItems ?? []).map { item in
            item.types.reduce(into: [:]) { $0[$1] = item.data(forType: $1) }
        }
    }

    private static func restore(_ saved: [[NSPasteboard.PasteboardType: Data]], to board: NSPasteboard) {
        board.clearContents()
        board.writeObjects(saved.map { types in
            let item = NSPasteboardItem()
            for (type, data) in types { item.setData(data, forType: type) }
            return item
        })
    }
}
