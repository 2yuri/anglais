import CoreGraphics

/// Where the icon and the popover go so that they never cover the selection. Cocoa coordinates: y grows upwards.
public struct Placement: Sendable {
    public static let iconSize: CGFloat = 30
    public static let popoverWidth: CGFloat = 400
    /// Width of the starting bar, which is centred on the pointer.
    private static let barWidth: CGFloat = 210
    private static let gap: CGFloat = 6
    private static let halfLine: CGFloat = 13
    /// Height of a typical answer. Fixed, so the popover does not switch sides while it grows.
    private static let usualHeight: CGFloat = 400

    let selection: CGRect
    let pointer: CGPoint
    let endsAtTop: Bool
    /// Set when the icon follows typed text instead of a selection.
    private let typed: (field: CGRect, end: CGRect)?
    public let iconSize: CGFloat
    private var popoverLeft: CGFloat?

    /// `bounds` is what the app reports, when it does; the drag itself covers for missing or wrong values.
    public init(bounds: CGRect?, start: CGPoint?, end: CGPoint) {
        let from = start ?? end
        let dragged = CGRect(x: min(from.x, end.x), y: min(from.y, end.y) - Self.halfLine,
                             width: abs(from.x - end.x), height: abs(from.y - end.y) + Self.halfLine * 2)
        if let bounds, start == nil || bounds.insetBy(dx: -40, dy: -40).contains(end) {
            selection = bounds
            pointer = start == nil ? CGPoint(x: bounds.maxX, y: bounds.minY) : end
        } else {
            selection = dragged
            pointer = end
        }
        endsAtTop = end.y > from.y + Self.halfLine
        typed = nil
        iconSize = Self.iconSize
    }

    /// For typed text. `textEnd` is its last character, nil or off the field when it cannot be seen.
    public init(field: CGRect, textEnd: CGRect?) {
        let corner = CGRect(x: field.maxX - 44, y: field.minY + 6, width: 0, height: 24)
        let end = textEnd.flatMap { field.insetBy(dx: -4, dy: -4).contains(CGPoint(x: $0.midX, y: $0.midY)) ? $0 : nil } ?? corner
        typed = (field, end)
        iconSize = 24
        // Keeps a chat box in view; a whole page cannot be, so there only the last line counts.
        selection = field.height <= 240 ? field : end
        pointer = CGPoint(x: end.maxX, y: end.midY)
        endsAtTop = false
    }

    /// For the card of one underlined word, lined up with it.
    public init(word: CGRect) {
        self.init(bounds: word, start: nil, end: CGPoint(x: word.midX, y: word.midY))
        popoverLeft = word.minX
    }

    /// Where the user is working, to pick the right screen.
    public var anchor: CGPoint { pointer }

    public func icon(on screen: CGRect) -> CGRect {
        let size = CGSize(width: iconSize, height: iconSize)
        if let typed { return Self.clamp(CGRect(origin: iconOrigin(after: typed.end, in: typed.field), size: size), to: screen) }
        let below = selection.minY - Self.gap - size.height
        let above = selection.maxY + Self.gap
        let fitsBelow = below >= screen.minY, fitsAbove = above + size.height <= screen.maxY
        let x = min(max(pointer.x, selection.minX), selection.maxX) - size.width / 2
        if fitsBelow || fitsAbove {
            return Self.clamp(CGRect(origin: CGPoint(x: x, y: fitsAbove && (endsAtTop || !fitsBelow) ? above : below), size: size), to: screen)
        }
        // The selection fills the screen from top to bottom: use the margin beside it.
        return Self.clamp(CGRect(origin: CGPoint(x: selection.maxX + Self.gap, y: pointer.y - size.height / 2), size: size), to: screen)
    }

    /// Right after the text; when that line is full, under it or above the field, never over the text.
    private func iconOrigin(after end: CGRect, in field: CGRect) -> CGPoint {
        let beside = end.maxX + 10
        if beside + iconSize <= field.maxX { return CGPoint(x: beside, y: end.midY - iconSize / 2) }
        let under = end.minY - Self.gap - iconSize
        return CGPoint(x: field.maxX - iconSize, y: under >= field.minY ? under : field.maxY + Self.gap)
    }

    public func popover(_ size: CGSize, on screen: CGRect) -> CGRect {
        let roomBelow = selection.minY - screen.minY, roomAbove = screen.maxY - selection.maxY
        let goesBelow = roomBelow >= Self.usualHeight || roomBelow >= roomAbove
        // Leaves room for the full width from the start, so the bar's icons stay put when the answer opens.
        let left = popoverLeft ?? min(max(pointer.x, selection.minX), selection.maxX) - Self.barWidth / 2
        let x = max(min(left, screen.maxX - (popoverLeft == nil ? Self.popoverWidth : size.width)), screen.minX)
        let y = goesBelow ? selection.minY - Self.gap - size.height : selection.maxY + Self.gap
        return Self.clamp(CGRect(origin: CGPoint(x: x, y: y), size: size), to: screen)
    }

    private static func clamp(_ rect: CGRect, to screen: CGRect) -> CGRect {
        CGRect(x: max(min(rect.minX, screen.maxX - rect.width), screen.minX),
               y: max(min(rect.minY, screen.maxY - rect.height), screen.minY), width: rect.width, height: rect.height)
    }
}
