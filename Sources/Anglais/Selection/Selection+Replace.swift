import AnglaisCore
import AppKit
import ApplicationServices

extension Selection {
    enum Outcome { case done, changed, partial }

    @MainActor
    private var isFrontmost: Bool { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }

    /// Turns the text into `newText`, touching only the words that differ when the app allows it.
    /// `wordsOnly` gives up instead of pasting over everything when it does not.
    @MainActor
    func replace(with newText: String, wordsOnly: Bool = false) async -> Outcome {
        let start = ContinuousClock.now
        let outcome = await tryReplacing(with: newText, wordsOnly: wordsOnly)
        Log.selection.notice("replace whole=\(isWholeField) wordsOnly=\(wordsOnly) hasText=\(text != nil) outcome=\(String(describing: outcome), privacy: .public) took=\(String(describing: ContinuousClock.now - start), privacy: .public)")
        return outcome
    }

    @MainActor
    private func tryReplacing(with newText: String, wordsOnly: Bool) async -> Outcome {
        guard isFrontmost else { return .changed }
        if let element, let text {
            // Never pastes on trust: what was reviewed must still be there.
            guard isWholeField ? SelectionReader.value(element) == text : await isStillSelected(element, text) else { return .changed }
            if let outcome = await replaceWords(in: element, from: text, to: newText) { return outcome }
            Log.selection.notice("word by word not possible here")
            guard !wordsOnly else { return .changed }
            guard await selectAll(element, text) else { return .changed }
        }
        await Clipboard.borrow { paste in paste(newText) }
        return .done
    }

    /// Nil when the app cannot select word by word, having changed nothing.
    @MainActor
    private func replaceWords(in element: AXUIElement, from text: String, to newText: String) async -> Outcome? {
        let changes = Replacement.between(text, newText)
        guard let range, !changes.isEmpty, changes.count <= 25 else { return nil }
        // A rehearsal first, so a mismatch shows up before anything is changed.
        guard let places = await SelectionReader.locate(changes, of: text, at: range.location, in: element), isFrontmost else { return nil }
        let original = text as NSString

        return await Clipboard.borrow { paste in
            // Last to first, so the positions still to come do not move.
            for (index, (change, place)) in zip(changes, places).reversed().enumerated() {
                let stopped: Outcome = index == 0 ? .changed : .partial
                guard isFrontmost, await SelectionReader.selectExactly(place, in: element, expecting: original.substring(with: change.range)) else { return stopped }
                let before = SelectionReader.value(element)
                change.text.isEmpty ? Clipboard.press(51, []) : paste(change.text) // Delete
                guard await SelectionReader.wait(3_000, until: { SelectionReader.value(element) != before }) else { return stopped }
            }
            return .done
        }
    }

    @MainActor
    private func isStillSelected(_ element: AXUIElement, _ text: String) async -> Bool {
        if SelectionReader.selectedText(element) == text { return true }
        return await selectAll(element, text)
    }

    @MainActor
    private func selectAll(_ element: AXUIElement, _ text: String) async -> Bool {
        if let range, await SelectionReader.select(range, in: element, expecting: text) { return true }
        guard isWholeField else { return SelectionReader.selectedText(element) == text }
        Clipboard.press(0) // A
        return await SelectionReader.wait { SelectionReader.isSelected(text, in: element) }
    }
}
