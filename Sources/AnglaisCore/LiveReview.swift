import Foundation

/// Corrections for text that is still being written. Works line by line, so a pause costs one call for
/// the line that changed instead of the whole text again.
public struct LiveReview: Sendable {
    public struct Mark: Equatable, Sendable {
        public let edit: Edit
        public let range: NSRange
    }

    private var known: [String: [Edit]] = [:]
    /// The last edits seen on each line, so marks stay up while that line is being changed.
    private var recent: [Int: [Edit]] = [:]
    private var ignored: Set<String> = []

    public init() {}

    /// Lines worth sending that have not been reviewed yet.
    public func unreviewed(in text: String) -> [String] {
        var seen: Set<String> = []
        return Self.lines(of: text).map { Self.key($0.text) }.filter { TextField.isWorthReviewing($0) && known[$0] == nil && seen.insert($0).inserted }
    }

    public mutating func store(_ edits: [Edit], for line: String) {
        if known.count > 500 { known.removeAll() }
        known[Self.key(line)] = edits
    }

    public mutating func marks(in text: String) -> [Mark] {
        var marks: [Mark] = []
        for (index, line) in Self.lines(of: text).enumerated() {
            let key = Self.key(line.text)
            if let edits = known[key] { recent[index] = edits }
            guard !key.isEmpty, let edits = known[key] ?? recent[index] else { continue }
            for item in Review(original: line.text, edits: edits).items where !ignored.contains(Self.id(item.edit)) {
                marks.append(Mark(edit: item.edit, range: NSRange(location: line.start + item.range.location, length: item.range.length)))
            }
        }
        return marks
    }

    public mutating func ignore(_ edit: Edit) { ignored.insert(Self.id(edit)) }

    public func text(accepting mark: Mark, in text: String) -> String {
        (text as NSString).replacingCharacters(in: mark.range, with: mark.edit.after)
    }

    /// Keeps what is left on the line, so accepting a correction does not pay for a new review.
    public mutating func accepted(_ mark: Mark, in text: String) {
        let newText = self.text(accepting: mark, in: text)
        for (index, line) in Self.lines(of: text).enumerated() where NSLocationInRange(mark.range.location, NSRange(location: line.start, length: line.text.utf16.count)) {
            guard var edits = known[Self.key(line.text)] ?? recent[index] else { return }
            if let used = edits.firstIndex(of: mark.edit) { edits.remove(at: used) }
            let newLines = Self.lines(of: newText)
            if index < newLines.count { store(edits, for: newLines[index].text) }
            recent[index] = edits
        }
    }

    /// The review of the whole text, when every line of it is already known.
    public mutating func review(of text: String) -> Review? {
        guard unreviewed(in: text).isEmpty else { return nil }
        return Review(original: text, edits: marks(in: text).map(\.edit))
    }

    private static func key(_ line: String) -> String { line.trimmingCharacters(in: .whitespacesAndNewlines) }
    private static func id(_ edit: Edit) -> String { edit.before + "\u{0}" + edit.after }

    private static func lines(of text: String) -> [(start: Int, text: String)] {
        let whole = text as NSString
        var lines: [(start: Int, text: String)] = []
        whole.enumerateSubstrings(in: NSRange(location: 0, length: whole.length), options: .byParagraphs) { line, range, _, _ in
            lines.append((range.location, line ?? ""))
        }
        return lines
    }
}
