// Draws the app icon from the same shape the app uses. Compiled by build.sh, together with Theme.swift.
import AppKit

@main
enum IconMaker {
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            for points in [16, 32, 128, 256, 512] {
                for scale in [1, 2] {
                    let side = points * scale
                    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
                    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
                    // Apple's grid: an 824-point tile on a 1024-point canvas.
                    let full = CGFloat(side), tile = CGRect(x: 0, y: 0, width: full, height: full).insetBy(dx: full * 100 / 1024, dy: full * 100 / 1024)
                    NSColor.white.setFill()
                    NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225).fill()
                    Mark.draw(in: tile.insetBy(dx: tile.width * 0.16, dy: tile.width * 0.16), caret: Theme.blue, bar: Theme.red)
                    let name = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
                    try? rep.representation(using: .png, properties: [:])?.write(to: folder.appending(path: name))
                }
            }
        }
    }
}
