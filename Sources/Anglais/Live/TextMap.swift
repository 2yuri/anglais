import AppKit
import ApplicationServices

/// Where the words of a field are on screen. Browsers only answer for each piece of text inside the field,
/// native apps for the field as a whole.
@MainActor
struct TextMap {
    let text: String
    private let element: AXUIElement
    private let pieces: [(element: AXUIElement, range: NSRange)]

    init(text: String, element: AXUIElement) {
        self.text = text
        self.element = element
        let whole = text as NSString
        var cursor = 0
        pieces = SelectionReader.textPieces(of: element).compactMap { piece in
            guard let value = SelectionReader.value(piece), !value.isEmpty else { return nil }
            let range = whole.range(of: value, options: .literal, range: NSRange(location: cursor, length: whole.length - cursor))
            guard range.location != NSNotFound else { return nil }
            cursor = NSMaxRange(range)
            return (piece, range)
        }
    }

    /// One box per line the range touches, leaving out what is scrolled out of `field`.
    func boxes(for range: NSRange, inside field: CGRect) -> [CGRect] {
        var lines: [CGRect] = []
        for word in words(in: range) {
            for box in box(for: word) where field.insetBy(dx: -2, dy: -2).contains(CGPoint(x: box.midX, y: box.midY)) {
                if let last = lines.last, abs(last.midY - box.midY) < 4 { lines[lines.count - 1] = last.union(box) } else { lines.append(box) }
            }
        }
        return lines
    }

    private func box(for word: NSRange) -> [CGRect] {
        let inPieces = pieces.compactMap { piece -> CGRect? in
            let part = NSIntersectionRange(piece.range, word)
            guard part.length > 0 else { return nil }
            return SelectionReader.bounds(of: CFRange(location: part.location - piece.range.location, length: part.length), in: piece.element)
        }
        if !inPieces.isEmpty { return inPieces }
        return SelectionReader.bounds(of: CFRange(location: word.location, length: word.length), in: element).map { [$0] } ?? []
    }

    private func words(in range: NSRange) -> [NSRange] {
        let text = text as NSString
        var words: [NSRange] = []
        var start: Int?
        for index in range.location...NSMaxRange(range) {
            let isBlank = index == NSMaxRange(range) || Unicode.Scalar(text.character(at: index)).map(CharacterSet.whitespacesAndNewlines.contains) ?? false
            if !isBlank { start = start ?? index } else if let from = start {
                words.append(NSRange(location: from, length: index - from))
                start = nil
            }
        }
        return words
    }
}
