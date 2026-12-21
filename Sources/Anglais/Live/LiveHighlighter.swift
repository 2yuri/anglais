import AnglaisCore
import AppKit

/// Underlines corrections right in the field being typed in, on a click-through layer over the other app.
@MainActor
final class LiveHighlighter {
    private static let maxCharacters = 4_000

    private var review = LiveReview()
    private var field: Selection?
    private var map: TextMap?
    private var drawn: [(mark: LiveReview.Mark, boxes: [CGRect])] = []
    private var layer: HighlightPanel?
    private var pause: Task<Void, Never>?
    private var clock: Timer?
    private var sending: Set<String> = []
    private var quietUntil = Date.distantPast
    private var retryAfter = Date.distantPast
    private var isReplacing = false

    func typed() {
        guard Settings.highlightsWhileTyping else { return }
        pause?.cancel()
        pause = Task {
            try? await Task.sleep(for: .milliseconds(700))
            if !Task.isCancelled { await check() }
        }
    }

    func scrolled() {
        guard layer != nil else { return }
        quietUntil = .now + 0.15
        hide()
    }

    func stop() {
        pause?.cancel()
        leaveField()
    }

    /// Leaves the pause alone: the user may already be typing in the next field.
    private func leaveField() {
        clock?.invalidate()
        clock = nil
        field = nil
        map = nil
        hide()
    }

    func knownReview(of text: String) -> Review? {
        Settings.highlightsWhileTyping ? review.review(of: text) : nil
    }

    func mark(at point: CGPoint) -> (mark: LiveReview.Mark, box: CGRect)? {
        for (mark, boxes) in drawn {
            if let box = boxes.first(where: { $0.insetBy(dx: -2, dy: -3).contains(point) }) { return (mark, box) }
        }
        return nil
    }

    func ignore(_ mark: LiveReview.Mark) {
        review.ignore(mark.edit)
        refresh()
    }

    /// False when the app does not allow changing just that word; nothing is touched then.
    func accept(_ mark: LiveReview.Mark) async -> Bool {
        guard let field, let element = field.element, let text = SelectionReader.value(element),
              let current = review.marks(in: text).first(where: { $0 == mark }) else { return false }
        isReplacing = true
        hide()
        defer {
            isReplacing = false
            refresh()
        }
        let whole = Selection(
            pid: field.pid, element: element, text: text, range: CFRange(location: 0, length: text.utf16.count),
            canReplace: true, placement: field.placement, isWholeField: true
        )
        guard await whole.replace(with: review.text(accepting: current, in: text), wordsOnly: true) == .done else { return false }
        review.accepted(current, in: text)
        return true
    }

    // MARK: Reviewing

    private func check() async {
        guard let found = await SelectionReader.readFieldWhenReady(), !Task.isCancelled, let text = found.text, text.count <= Self.maxCharacters else { return }
        if let old = field?.element, let new = found.element, !CFEqual(old, new) { map = nil }
        field = found
        if clock == nil {
            // Follows the field while it scrolls, moves or changes; stops by itself when focus leaves it.
            clock = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
        }
        refresh()

        guard retryAfter < .now else { return }
        let client = OpenAIClient(key: KeyStore.read())
        for line in review.unreviewed(in: text).filter({ !sending.contains($0) }).prefix(6) {
            sending.insert(line)
            Task {
                do {
                    let edits = try await client.review(line).items.map(\.edit)
                    review.store(edits, for: line)
                } catch {
                    // Without a key or credit there is no point in insisting; anything else may pass in a moment.
                    // Stays quiet either way: clicking the icon says why.
                    let isLasting = [.missingKey, .badKey, .noCredit].contains(error as? ServiceError)
                    retryAfter = .now + (isLasting ? 60 : 3)
                    Log.live.notice("live review failed: \(String(describing: error), privacy: .public)")
                }
                sending.remove(line)
                refresh()
            }
        }
    }

    // MARK: Drawing

    private func refresh() {
        guard !isReplacing, let field, let element = field.element else { return }
        // The app's own spell checker and pop-ups borrow the focus for a moment; only typing elsewhere ends this.
        guard Settings.highlightsWhileTyping, !SelectionReader.isTypingElsewhere(than: element, pid: field.pid), let text = SelectionReader.value(element) else { return leaveField() }
        guard quietUntil < .now else { return }
        let marks = review.marks(in: text)
        guard !marks.isEmpty, let frame = SelectionReader.frame(of: element) else { return hide() }

        if map?.text != text { map = TextMap(text: text, element: element) }
        // Most ticks nothing moved, and one box is enough to know.
        if layer != nil, marks == drawn.map(\.mark), let first = drawn.first(where: { !$0.boxes.isEmpty }), map?.boxes(for: first.mark.range, inside: frame) == first.boxes { return }
        drawn = marks.map { ($0, map?.boxes(for: $0.range, inside: frame) ?? []) }
        if drawn.allSatisfy({ $0.boxes.isEmpty }) {
            SelectionReader.enableGeometry(for: field.pid)
            map = nil
            Log.live.notice("live no boxes for \(marks.count) marks")
            return hide()
        }
        if layer == nil { layer = HighlightPanel() }
        layer?.show(drawn.flatMap { item in item.boxes.map { ($0, item.mark.edit.kind) } })
    }

    private func hide() {
        layer?.orderOut(nil)
        layer = nil
        drawn = []
    }
}

final class HighlightPanel: FloatingPanel {
    let canvas = Canvas()

    init() {
        super.init(content: canvas)
        level = .floating
        ignoresMouseEvents = true
        hasShadow = false
    }

    func show(_ boxes: [(box: CGRect, kind: Edit.Kind)]) {
        guard let first = boxes.first else { return }
        let area = boxes.reduce(first.box) { $0.union($1.box) }.insetBy(dx: -4, dy: -6)
        setFrame(area, display: false)
        canvas.boxes = boxes.map { (CGRect(x: $0.box.minX - area.minX, y: area.maxY - $0.box.maxY, width: $0.box.width, height: $0.box.height), $0.kind) }
        canvas.needsDisplay = true
        orderFrontRegardless()
    }

    final class Canvas: NSView {
        var boxes: [(box: CGRect, kind: Edit.Kind)] = []
        override var isFlipped: Bool { true }

        override func draw(_ dirtyRect: NSRect) {
            for (box, kind) in boxes {
                let color = kind == .error ? Theme.red : Theme.amber
                color.withAlphaComponent(0.13).setFill()
                NSBezierPath(roundedRect: box.insetBy(dx: -1, dy: 0), xRadius: 3, yRadius: 3).fill()
                color.setStroke()
                NSBezierPath.wave(under: box).stroke()
            }
        }
    }
}
