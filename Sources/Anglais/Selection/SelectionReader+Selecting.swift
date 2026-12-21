import AnglaisCore
import AppKit
import ApplicationServices

/// Selecting an exact piece of text in another app, and making sure it worked.
extension SelectionReader {
    /// Where each change sits for `element`. Browsers count some line breaks and skip others, so positions
    /// drift by a few characters after each one; this finds the drift by checking what gets selected.
    static func locate(_ changes: [Replacement], of text: String, at start: Int, in element: AXUIElement) async -> [CFRange]? {
        let whole = text as NSString
        var drift = 0
        var places: [CFRange] = []
        for change in changes {
            let landmark = change.landmark(in: text)
            let expected = whole.substring(with: landmark)
            let breaks = whole.substring(to: landmark.location).filter(\.isNewline).count
            let nearby = breaks == 0 ? [0] : [drift, 0] + (1...min(breaks + 1, 40)).flatMap { [-$0, $0] }
            var found = false
            for candidate in nearby where start + landmark.location + candidate >= 0 {
                let range = CFRange(location: start + landmark.location + candidate, length: landmark.length)
                if await settles(on: range, in: element, patience: nearby.count == 1 ? 10 : 2, { isExactly(expected, in: element) }) {
                    drift = candidate
                    found = true
                    break
                }
            }
            guard found else { return nil }
            let place = CFRange(location: start + change.range.location + drift, length: change.range.length)
            // Only the end of a line can still go wrong from here.
            let next = NSMaxRange(change.range)
            if next == whole.length || CharacterSet.newlines.contains(Unicode.Scalar(whole.character(at: next)) ?? " ") {
                guard await selectExactly(place, in: element, expecting: whole.substring(with: change.range)) else { return nil }
            }
            places.append(place)
        }
        return places
    }

    static func select(_ range: CFRange, in element: AXUIElement, expecting text: String) async -> Bool {
        await settles(on: range, in: element, patience: 10) { isSelected(text, in: element) }
    }

    /// Selects `text` and nothing else. At the end of a line browsers also take the start of the next one, and
    /// replacing that would join the two lines; there it selects one character less and extends by keyboard.
    static func selectExactly(_ range: CFRange, in element: AXUIElement, expecting text: String) async -> Bool {
        if await settles(on: range, in: element, patience: 4, { isExactly(text, in: element) }) { return true }
        guard let last = text.last else { return false }
        let shorter = CFRange(location: range.location, length: range.length - last.utf16.count)
        guard set(shorter, in: element), await wait(until: { isExactly(String(text.dropLast()), in: element) || (shorter.length == 0 && selectedText(element) == nil) }) else { return false }
        Clipboard.press(124, .maskShift) // Right arrow
        return await wait { isExactly(text, in: element) }
    }

    /// Selects `range` and waits for `check`, giving up as soon as the app confirms the selection and it is still
    /// not right. `patience` is how many confirmations that takes.
    private static func settles(on range: CFRange, in element: AXUIElement, patience: Int, _ check: () -> Bool) async -> Bool {
        guard set(range, in: element) else { return false }
        var confirmations = 0
        return await wait(patience > 5 ? 500 : 100, giveUp: {
            if let now = selectedRange(element), now.location == range.location, now.length == range.length { confirmations += 1 }
            return confirmations > patience
        }, until: check)
    }

    private static func set(_ range: CFRange, in element: AXUIElement) -> Bool {
        var range = range
        guard let value = AXValueCreate(.cfRange, &range) else { return false }
        return AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, value) == .success
    }

    /// Same characters, taking any blank for any other: web pages mix plain and non-breaking spaces.
    private static func isExactly(_ text: String, in element: AXUIElement) -> Bool {
        func plain(_ text: String) -> String { String(text.map { $0.isWhitespace ? " " : $0 }) }
        return selectedText(element).map(plain) == plain(text)
    }

    /// Web editors report line breaks differently in the value and in the selection, so blanks do not count.
    static func isSelected(_ text: String, in element: AXUIElement) -> Bool {
        guard let selected = selectedText(element), !selected.isEmpty else { return false }
        return selected.filter { !$0.isWhitespace } == text.filter { !$0.isWhitespace }
    }

    /// Other apps answer when they can, usually within a few milliseconds.
    static func wait(_ milliseconds: Int = 500, giveUp: () -> Bool = { false }, until condition: () -> Bool) async -> Bool {
        let end = ContinuousClock.now + .milliseconds(milliseconds)
        while ContinuousClock.now < end {
            if condition() { return true }
            if giveUp() { return false }
            try? await Task.sleep(for: .milliseconds(4))
        }
        return condition()
    }
}
