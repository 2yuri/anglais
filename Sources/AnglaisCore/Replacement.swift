import Foundation

/// One stretch of text to swap. Editing only what changed keeps the formatting, links and mentions around it.
public struct Replacement: Equatable, Sendable {
    public let range: NSRange
    public let text: String

    /// The word-level changes that turn `old` into `new`, in reading order. Every range has something to
    /// select, because an empty selection cannot be checked before pasting over it.
    public static func between(_ old: String, _ new: String) -> [Replacement] {
        let before = words(old), after = words(new)
        var removed: Set<Int> = [], inserted: Set<Int> = []
        for change in after.difference(from: before) {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var starts = [0]
        for word in before { starts.append(starts[starts.count - 1] + word.utf16.count) }

        var spans: [(old: Range<Int>, new: Range<Int>)] = []
        var i = 0, j = 0
        while i < before.count || j < after.count {
            guard removed.contains(i) || inserted.contains(j) else {
                i += 1
                j += 1
                continue
            }
            var from = i, to = j
            while removed.contains(i) || inserted.contains(j) {
                if removed.contains(i) { i += 1 } else { j += 1 }
            }
            if from == i { // Nothing but new words: take a neighbour along.
                if let last = spans.last, last.old.upperBound == i {
                    spans[spans.count - 1] = (last.old, last.new.lowerBound..<j)
                    continue
                }
                let canTakeNext = i < before.count
                // A mention or link is a single object in most editors, so it is better left whole.
                if from > 0, !(canTakeNext && isObject(before[from - 1])) {
                    from -= 1
                    to -= 1
                } else if canTakeNext {
                    i += 1
                    j += 1
                }
            }
            spans.append((from..<i, to..<j))
        }

        return spans.map { span in
            var oldPart = before[span.old].joined(), newPart = after[span.new].joined()
            // Keeps clear of the space or full stop after the word, which editors like to "fix" on paste.
            while let last = oldPart.last, last == newPart.last, oldPart.count > 1 {
                oldPart.removeLast()
                newPart.removeLast()
            }
            // Starting inside the word makes the new letters take its bold or italics.
            var location = starts[span.old.lowerBound]
            while oldPart.count > 1, let first = oldPart.first, first == newPart.first {
                oldPart.removeFirst()
                newPart.removeFirst()
                location += first.utf16.count
            }
            return Replacement(range: NSRange(location: location, length: oldPart.utf16.count), text: newPart)
        }
    }

    private static func isObject(_ word: String) -> Bool { word.hasPrefix("@") || word.contains("://") }

    /// A wider stretch of the same line, enough to recognise the place: a lone "a" could match the wrong one.
    public func landmark(in text: String) -> NSRange {
        let text = text as NSString
        var start = range.location, end = NSMaxRange(range)
        func isBreak(_ index: Int) -> Bool { [10, 13, 0x2028, 0x2029].contains(text.character(at: index)) }
        func isBlank(_ index: Int) -> Bool { Unicode.Scalar(text.character(at: index)).map(CharacterSet.whitespacesAndNewlines.contains) ?? false }
        func isWord(_ index: Int) -> Bool { Unicode.Scalar(text.character(at: index)).map(CharacterSet.alphanumerics.contains) ?? false }
        while start > 0, range.location - start < 12, !isBreak(start - 1) { start -= 1 }
        while end < text.length, end - NSMaxRange(range) < 12, !isBreak(end) { end += 1 }
        // Browsers stretch a selection that touches either end of a line, so stay just inside it.
        if end - start > 1, end == text.length || isBreak(end) { end -= 1 }
        while start < range.location, start < end - 1, !isWord(start) { start += 1 }
        while end > NSMaxRange(range), isBlank(end - 1) { end -= 1 }
        return text.rangeOfComposedCharacterSequences(for: NSRange(location: start, length: end - start))
    }

    /// Words, each with the blanks that follow it.
    private static func words(_ text: String) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text {
            if !character.isWhitespace, current.last?.isWhitespace == true {
                result.append(current)
                current = ""
            }
            current.append(character)
        }
        return current.isEmpty ? result : result + [current]
    }
}
