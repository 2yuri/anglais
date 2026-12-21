import AnglaisCore
import SwiftUI

/// The reviewed text with wavy underlines on pending edits. Clicking one selects it.
struct MarkedText: NSViewRepresentable {
    let review: Review
    let selected: Int?
    let onSelect: (Int) -> Void

    func makeNSView(context: Context) -> MarkedTextView { MarkedTextView() }

    func updateNSView(_ view: MarkedTextView, context: Context) {
        view.onSelect = onSelect
        view.show(review, selected: selected)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: MarkedTextView, context: Context) -> CGSize? {
        let width = proposal.width ?? 368
        return CGSize(width: width, height: nsView.height(width: width))
    }
}

final class MarkedTextView: NSView {
    private struct Mark {
        let id: Int
        let range: NSRange
        let kind: Edit.Kind
        let label: String
    }

    private static let inset = CGSize(width: 2, height: 3)
    var onSelect: (Int) -> Void = { _ in }
    private let storage = NSTextStorage()
    private let layout = NSLayoutManager()
    private let container = NSTextContainer()
    private var marks: [Mark] = []
    private var selected: Int?

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init() {
        super.init(frame: .zero)
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ review: Review, selected: Int?) {
        let (text, ranges) = review.rendered()
        let edits = Dictionary(uniqueKeysWithValues: review.items.map { ($0.id, $0.edit) })
        marks = ranges.compactMap { mark in
            edits[mark.id].map { Mark(id: mark.id, range: mark.range, kind: $0.kind, label: Phrase.suggestion.text($0.before, $0.after)) }
        }
        self.selected = selected
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 8
        let styled = NSMutableAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: 14), .foregroundColor: Theme.text, .paragraphStyle: style,
        ])
        for mark in marks {
            styled.addAttribute(.foregroundColor, value: mark.kind == .error ? Theme.redText : Theme.amberText, range: mark.range)
        }
        storage.setAttributedString(styled)
        needsDisplay = true
        window?.invalidateCursorRects(for: self)
    }

    func height(width: CGFloat) -> CGFloat {
        container.size = CGSize(width: width - Self.inset.width * 2, height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        return ceil(layout.usedRect(for: container).height) + Self.inset.height * 2 + 2
    }

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        _ = height(width: size.width)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let origin = CGPoint(x: Self.inset.width, y: Self.inset.height)
        for mark in marks {
            let line = mark.kind == .error ? Theme.red : Theme.amber
            for rect in rects(for: mark.range) {
                let box = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
                (mark.kind == .error ? Theme.redSoft : Theme.amberSoft).setFill()
                box.fill()
                line.setStroke()
                if mark.id == selected { box.stroke() }
                NSBezierPath.wave(under: rect).stroke()
            }
        }
        layout.drawGlyphs(forGlyphRange: layout.glyphRange(for: container), at: origin)
    }

    /// One box per line the range touches, sized to the font rather than to the line spacing.
    private func rects(for range: NSRange) -> [CGRect] {
        let height = layout.defaultLineHeight(for: .systemFont(ofSize: 14))
        let text = storage.string as NSString
        var result: [CGRect] = []
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)) { [self] _, _, _, line, _ in
            var part = NSIntersectionRange(layout.characterRange(forGlyphRange: line, actualGlyphRange: nil), range)
            // The space where a line wraps would stretch the box to the edge.
            while part.length > 0, let last = Unicode.Scalar(text.character(at: NSMaxRange(part) - 1)), CharacterSet.whitespacesAndNewlines.contains(last) {
                part.length -= 1
            }
            guard part.length > 0 else { return }
            let rect = layout.boundingRect(forGlyphRange: layout.glyphRange(forCharacterRange: part, actualCharacterRange: nil), in: container)
            result.append(CGRect(x: rect.minX + Self.inset.width - 1.5, y: rect.minY + Self.inset.height - 1, width: rect.width + 3, height: height + 2))
        }
        return result
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let mark = marks.first(where: { rects(for: $0.range).contains { $0.insetBy(dx: 0, dy: -3).contains(point) } }) { onSelect(mark.id) }
    }

    override func resetCursorRects() {
        for rect in marks.flatMap({ rects(for: $0.range) }) { addCursorRect(rect, cursor: .pointingHand) }
    }

    override func isAccessibilityElement() -> Bool { false }

    override func accessibilityChildren() -> [Any]? {
        let whole = NSAccessibilityElement()
        whole.setAccessibilityRole(.staticText)
        whole.setAccessibilityValue(storage.string)
        whole.setAccessibilityParent(self)
        whole.setAccessibilityFrameInParentSpace(bounds)
        return [whole] + marks.map { mark in
            let element = MarkElement { [weak self] in self?.onSelect(mark.id) }
            element.setAccessibilityRole(.button)
            element.setAccessibilityLabel(mark.label)
            element.setAccessibilityParent(self)
            element.setAccessibilityFrameInParentSpace(rects(for: mark.range).first ?? .zero)
            return element
        }
    }
}

private final class MarkElement: NSAccessibilityElement {
    private let action: () -> Void
    init(action: @escaping () -> Void) { self.action = action }
    override func accessibilityPerformPress() -> Bool { action(); return true }
}

extension NSBezierPath {
    /// The proofreader's wavy line, for flipped views.
    static func wave(under rect: CGRect) -> NSBezierPath {
        let path = NSBezierPath()
        path.lineWidth = 1.5
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        var x = rect.minX + 2, low = true
        path.move(to: CGPoint(x: x, y: rect.maxY + 2))
        while x + 3 <= rect.maxX - 1 {
            x += 3
            low.toggle()
            path.line(to: CGPoint(x: x, y: rect.maxY + (low ? 2 : -0.5)))
        }
        return path
    }
}
