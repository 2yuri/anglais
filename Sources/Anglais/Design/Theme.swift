import AppKit
import SwiftUI

/// Every colour of the interface, as (light, dark).
enum Theme {
    static let surface = color(0xFFFFFF, 0x1E1F23)
    static let subtle = color(0xF2F2EF, 0x2B2C31)
    static let text = color(0x17181C, 0xF3F3F1)
    static let muted = color(0x5F6169, 0xA8AAB3)
    static let border = color(0xE1E0DA, 0x3A3B42)
    static let blue = color(0x2340E0, 0x93A3FF)
    static let onBlue = color(0xFFFFFF, 0x14172E)
    static let red = color(0xD3302A, 0xFF8078)
    static let redSoft = color(0xFCE8E6, 0x4A2725)
    static let redText = color(0xA8231E, 0xFF9F98)
    static let amber = color(0xC98A00, 0xF5C93B)
    static let amberSoft = color(0xFFF2CC, 0x3D341A)
    static let amberText = color(0x7A5200, 0xF8DE85)
    static let tabActive = color(0xFFFFFF, 0x44464E)
    static let trackOff = color(0xC9C8C1, 0x4A4B53)
    static let knobOff = color(0xFFFFFF, 0xC9CAD1)

    private static func color(_ light: UInt32, _ dark: UInt32) -> NSColor {
        func rgb(_ hex: UInt32) -> NSColor {
            NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? rgb(dark) : rgb(light) }
    }
}

extension Color {
    init(_ token: KeyPath<Theme.Type, NSColor>) { self.init(nsColor: Theme.self[keyPath: token]) }
}

/// The proofreader's caret with a correction bar, drawn on a 120-point grid.
enum Mark {
    static func draw(in rect: CGRect, caret: NSColor, bar: NSColor) {
        let scale = rect.width / 120
        func stroke(_ points: [(CGFloat, CGFloat)], _ color: NSColor) {
            let path = NSBezierPath()
            path.lineWidth = 18 * scale
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            for (index, point) in points.enumerated() {
                let position = CGPoint(x: rect.minX + point.0 * scale, y: rect.minY + (120 - point.1) * scale)
                index == 0 ? path.move(to: position) : path.line(to: position)
            }
            color.setStroke()
            path.stroke()
        }
        stroke([(23, 87), (60, 24), (97, 87)], caret)
        stroke([(50, 95), (70, 95)], bar)
    }

    static func image(size: CGFloat, template: Bool = false) -> NSImage {
        let image = NSImage(size: CGSize(width: size, height: size), flipped: false) { rect in
            draw(in: rect, caret: template ? .black : Theme.blue, bar: template ? .black : Theme.red)
            return true
        }
        image.isTemplate = template
        return image
    }
}

struct MarkView: View {
    let size: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(nsImage: Mark.image(size: size)).id(scheme).accessibilityHidden(true)
    }
}
