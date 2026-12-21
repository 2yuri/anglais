import Foundation

public struct Edit: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case error = "err", improvement = "imp" }
    public let before: String
    public let after: String
    public let kind: Kind
    public let why: String

    /// One letter each: the model writes these names for every edit, and writing is what takes time.
    private enum CodingKeys: String, CodingKey { case before = "b", after = "a", kind = "k", why = "w" }

    public init(before: String, after: String, kind: Kind, why: String) {
        self.before = before
        self.after = after
        self.kind = kind
        self.why = why
    }
}

extension Edit {
    /// Now and then the model lets a piece of its own format or an invisible character slip into the text.
    func cleaned(for original: String) -> Edit? {
        var text = String(after.unicodeScalars.filter { !["\u{200B}", "\u{200C}", "\u{2060}", "\u{FEFF}"].contains($0) && !($0.value < 32 && $0 != "\n" && $0 != "\t") })
        // Dropping a spare word or two is a correction; dropping more, or everything, is losing what was written.
        let words = before.split(whereSeparator: \.isWhitespace).count
        if text.allSatisfy(\.isWhitespace), words > 2 || words == original.split(whereSeparator: \.isWhitespace).count { return nil }
        for brace in ["{", "}"] where text.contains(brace) && !original.contains(brace) { return nil }
        // Spaces around the word belong to the text, not to the correction.
        if before.last?.isWhitespace == false { while text.last?.isWhitespace == true { text.removeLast() } }
        if before.first?.isWhitespace == false { while text.first?.isWhitespace == true { text.removeFirst() } }
        return Edit(before: before, after: text, kind: kind, why: why)
    }

    /// When only punctuation or capitals change in a phrase, the words that change. Marks stay on the right word,
    /// and two edits that share a word no longer block each other.
    var wordByWord: [(offset: Int, edit: Edit)]? {
        let old = before.split(whereSeparator: \.isWhitespace), new = after.split(whereSeparator: \.isWhitespace)
        func letters(_ word: Substring) -> String { word.lowercased().filter { $0.isLetter || $0.isNumber } }
        guard old.count > 1, old.count == new.count, zip(old, new).allSatisfy({ !letters($0).isEmpty && letters($0) == letters($1) }) else { return nil }
        return zip(old, new).filter { $0 != $1 }.map { old, new in
            (before.utf16.distance(from: before.startIndex, to: old.startIndex), Edit(before: String(old), after: String(new), kind: kind, why: why))
        }
    }

    /// "friend" → "," means "add a comma after friend". Taken literally it would delete the word.
    var keepingTheWord: Edit {
        func hasWord(_ text: String) -> Bool { text.unicodeScalars.contains(where: CharacterSet.alphanumerics.contains) }
        let mark = after.trimmingCharacters(in: .whitespaces)
        // A missing full stop is common in chats, so it is a suggestion rather than a mistake.
        if after == before + "." { return Edit(before: before, after: after, kind: .improvement, why: why) }
        // The same slip in reverse: "Yes I" → "Yes,".
        let old = before.split(whereSeparator: \.isWhitespace), new = after.split(whereSeparator: \.isWhitespace)
        if let end = mark.last, ",.;:!?".contains(end), !new.isEmpty, new.count < old.count, before.last?.isPunctuation == false,
           zip(old, new).allSatisfy({ $0 == $1 || $0 + String(end) == $1 }), hasWord(after) {
            return Edit(before: before, after: after + " " + old[new.count...].joined(separator: " "), kind: kind, why: why)
        }
        // The same slip with more words: "friend how" → ", how".
        if let first = mark.first, ",.;:!?".contains(first), let start = before.first, start.isLetter || start.isNumber {
            let rest = mark.dropFirst().trimmingCharacters(in: .whitespaces)
            let whole = before.trimmingCharacters(in: .whitespaces)
            if hasWord(rest), whole.hasSuffix(rest), whole != rest {
                let lost = whole.dropLast(rest.count).trimmingCharacters(in: .whitespaces)
                return Edit(before: before, after: "\(lost)\(first) \(rest)", kind: kind, why: why)
            }
        }
        guard hasWord(before), !mark.isEmpty, mark.unicodeScalars.allSatisfy(CharacterSet.punctuationCharacters.contains) else { return self }
        let blanks = String(before.reversed().prefix { $0.isWhitespace })
        var word = String(before.dropLast(blanks.count))
        let fixed: String
        if ["¿", "¡", "(", "“", "«"].contains(mark) {
            fixed = mark + word
        } else {
            while let last = word.last, ",.;:!?…".contains(last) { word.removeLast() }
            fixed = word + mark
        }
        return Edit(before: before, after: fixed + blanks, kind: kind, why: why)
    }
}

/// The original text plus the edits found in it, each pending, accepted or ignored.
public struct Review: Equatable, Sendable {
    public enum Status: Sendable { case pending, accepted, ignored }

    public struct Item: Identifiable, Equatable, Sendable {
        public let id: Int
        public let edit: Edit
        public let range: NSRange
        public var status: Status = .pending
    }

    public let original: String
    public private(set) var items: [Item]

    private var cursor = 0

    public init(original: String, edits: [Edit]) {
        self.original = original
        items = []
        for edit in edits { add(edit) }
    }

    /// Edits can arrive one at a time; the ones already accepted or ignored stay that way.
    public mutating func add(_ edit: Edit) {
        guard var edit = edit.cleaned(for: original)?.keepingTheWord else { return }
        if let words = edit.wordByWord {
            guard let phrase = Self.locate(edit.before, in: original as NSString, from: cursor, avoiding: [])
                ?? Self.locate(edit.before, in: original as NSString, from: 0, avoiding: []) else { return }
            for word in words {
                cursor = phrase.location + word.offset
                add(word.edit)
            }
            return
        }
        guard !edit.before.isEmpty, edit.before != edit.after else { return }
        let text = original as NSString
        let taken = items.map(\.range)
        // They come in reading order, so look ahead first; go back only if that fails.
        guard var range = Self.locate(edit.before, in: text, from: cursor, avoiding: taken)
            ?? Self.locate(edit.before, in: text, from: 0, avoiding: taken) else { return }
        let trimmed = Self.withoutNeighbours(edit.after, before: text.substring(to: range.location), after: text.substring(from: NSMaxRange(range)))
        if trimmed != edit.after {
            guard trimmed != edit.before else { return }
            edit = Edit(before: edit.before, after: trimmed, kind: edit.kind, why: edit.why)
        }
        // "so" → ", so": the comma goes against the word before, not after the space.
        if let first = edit.after.first, ",.;:!?".contains(first), edit.before.first?.isLetter == true,
           range.location > 0, text.character(at: range.location - 1) == 32, !taken.contains(where: { NSLocationInRange(range.location - 1, $0) }) {
            range = NSRange(location: range.location - 1, length: range.length + 1)
            edit = Edit(before: " " + edit.before, after: edit.after, kind: edit.kind, why: edit.why)
        }
        // The mark it wants to add is already there, right after the word.
        if let mark = edit.after.last, ",.;:!?".contains(mark), edit.after.dropLast() == edit.before,
           NSMaxRange(range) < text.length, text.substring(from: NSMaxRange(range)).first == mark { return }
        items.append(Item(id: items.count, edit: edit, range: range))
        items.sort { $0.range.location < $1.range.location }
        cursor = NSMaxRange(range)
    }

    public var pending: [Item] { items.filter { $0.status == .pending } }
    public var acceptedCount: Int { items.filter { $0.status == .accepted }.count }

    public func pendingCount(_ kind: Edit.Kind) -> Int {
        pending.filter { $0.edit.kind == kind }.count
    }

    public mutating func set(_ status: Status, for id: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].status = status
    }

    public mutating func acceptAll() {
        for index in items.indices where items[index].status == .pending {
            items[index].status = .accepted
        }
    }

    /// The text with accepted edits applied, and where each pending edit now sits in it.
    public func rendered() -> (text: String, marks: [(id: Int, range: NSRange)]) {
        let result = NSMutableString(string: original)
        var marks: [(id: Int, range: NSRange)] = []
        var shift = 0
        for item in items {
            let range = NSRange(location: item.range.location + shift, length: item.range.length)
            switch item.status {
            case .accepted:
                result.replaceCharacters(in: range, with: item.edit.after)
                shift += (item.edit.after as NSString).length - range.length
            case .pending:
                marks.append((item.id, range))
            case .ignored:
                break
            }
        }
        return (result as String, marks)
    }

    /// Asked for one word, the model may answer with the whole sentence. Pasting that would repeat what is
    /// already around the word, so the repeated part goes.
    private static func withoutNeighbours(_ replacement: String, before: String, after: String) -> String {
        var result = Substring(replacement)
        for index in result.indices.reversed() where index > result.startIndex && result[result.index(before: index)].isWhitespace {
            let lead = result[..<index]
            if lead.contains(where: \.isLetter), before.hasSuffix(lead) {
                result = result[index...]
                break
            }
        }
        for index in result.indices where index > result.startIndex && result[index].isWhitespace {
            let tail = result[index...]
            if tail.contains(where: \.isLetter), after.hasPrefix(tail) { return String(result[..<index]) }
        }
        return String(result)
    }

    private static func locate(_ needle: String, in text: NSString, from start: Int, avoiding taken: [NSRange]) -> NSRange? {
        var from = start
        while from < text.length {
            let range = text.range(of: needle, options: .literal, range: NSRange(location: from, length: text.length - from))
            guard range.location != NSNotFound else { return nil }
            if isWhole(range, in: text), !taken.contains(where: { NSIntersectionRange($0, range).length > 0 }) {
                return range
            }
            from = range.location + 1
        }
        return nil
    }

    /// False when the match starts or ends in the middle of a word ("a" inside "have").
    private static func isWhole(_ range: NSRange, in text: NSString) -> Bool {
        func isWord(_ index: Int) -> Bool {
            guard index >= 0, index < text.length, let scalar = Unicode.Scalar(text.character(at: index)) else { return false }
            return CharacterSet.alphanumerics.contains(scalar)
        }
        let end = NSMaxRange(range)
        return !(isWord(range.location - 1) && isWord(range.location)) && !(isWord(end - 1) && isWord(end))
    }
}

/// Splits off the blank edges of a selection, so they survive a replacement untouched.
public struct SelectedText: Equatable, Sendable {
    public let leading: String
    public let body: String
    public let trailing: String

    public init(_ raw: String) {
        let blank = CharacterSet.whitespacesAndNewlines
        body = raw.trimmingCharacters(in: blank)
        if body.isEmpty {
            leading = raw
            trailing = ""
        } else {
            leading = String(raw.unicodeScalars.prefix { blank.contains($0) })
            trailing = String(String.UnicodeScalarView(raw.unicodeScalars.reversed().prefix { blank.contains($0) }.reversed()))
        }
    }

    public func wrapping(_ newBody: String) -> String { leading + newBody + trailing }
}
