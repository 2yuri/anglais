import XCTest
import AnglaisCore

final class PlacementTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1400, height: 900)
    private let selection = CGRect(x: 300, y: 500, width: 400, height: 60)

    func testIconGoesWhereTheMouseWasReleasedNotWhereItStarted() {
        let topLeft = CGPoint(x: 310, y: 550), bottomRight = CGPoint(x: 690, y: 510)
        let down = Placement(bounds: selection, start: topLeft, end: bottomRight).icon(on: screen)
        XCTAssertLessThan(down.maxY, selection.minY)
        XCTAssertEqual(down.midX, 690)
        let up = Placement(bounds: selection, start: bottomRight, end: topLeft).icon(on: screen)
        XCTAssertGreaterThan(up.minY, selection.maxY)
        XCTAssertEqual(up.midX, 310)
    }

    func testStaysOffTheTextWhenTheAppReportsNoBoundsOrWrongOnes() {
        let start = CGPoint(x: 600, y: 500), end = CGPoint(x: 300, y: 502)
        for bounds in [nil, CGRect(x: 0, y: 0, width: 10, height: 10)] {
            let icon = Placement(bounds: bounds, start: start, end: end).icon(on: screen)
            XCTAssertLessThan(icon.maxY, 490)
            XCTAssertEqual(icon.midX, 300)
        }
    }

    func testFlipsAtTheScreenEdge() {
        let low = CGRect(x: 300, y: 10, width: 400, height: 20)
        let placement = Placement(bounds: low, start: CGPoint(x: 310, y: 20), end: CGPoint(x: 690, y: 20))
        XCTAssertGreaterThan(placement.icon(on: screen).minY, low.maxY)
        XCTAssertGreaterThan(placement.popover(CGSize(width: 400, height: 380), on: screen).minY, low.maxY)
    }

    func testFullHeightSelectionUsesTheMargin() {
        let tall = CGRect(x: 300, y: -500, width: 400, height: 2000)
        XCTAssertGreaterThan(Placement(bounds: tall, start: nil, end: .zero).icon(on: screen).minX, tall.maxX)
    }

    func testTypingIconFollowsTheTextWithoutCoveringIt() {
        let field = CGRect(x: 300, y: 100, width: 500, height: 60)
        let short = CGRect(x: 420, y: 125, width: 8, height: 18), full = CGRect(x: 785, y: 125, width: 8, height: 18)
        let after = Placement(field: field, textEnd: short)
        XCTAssertEqual(after.icon(on: screen).minX, short.maxX + 10)
        XCTAssertEqual(after.icon(on: screen).midY, short.midY)
        XCTAssertGreaterThan(Placement(field: field, textEnd: full).icon(on: screen).minY, field.maxY)
        XCTAssertGreaterThan(after.popover(CGSize(width: 400, height: 380), on: screen).minY, field.maxY)
        let hidden = Placement(field: field, textEnd: CGRect(x: 420, y: -900, width: 8, height: 18)).icon(on: screen)
        XCTAssertTrue(field.contains(hidden))
    }

    func testIconsDoNotMoveSidewaysWhenTheBarOpens() {
        for x in [CGFloat(20), 690, 1390] {
            let placement = Placement(bounds: nil, start: CGPoint(x: x, y: 600), end: CGPoint(x: x, y: 600))
            let bar = placement.popover(CGSize(width: 210, height: 48), on: screen)
            let open = placement.popover(CGSize(width: 400, height: 380), on: screen)
            XCTAssertEqual(bar.minX, open.minX)
            XCTAssertTrue(screen.contains(open))
        }
    }

    func testPopoverKeepsItsSideAndEdgeWhileItGrows() {
        let placement = Placement(bounds: selection, start: CGPoint(x: 310, y: 550), end: CGPoint(x: 690, y: 510))
        let small = placement.popover(CGSize(width: 400, height: 180), on: screen), big = placement.popover(CGSize(width: 400, height: 380), on: screen)
        XCTAssertEqual(small.maxY, big.maxY)
        XCTAssertLessThan(big.maxY, selection.minY)
    }
}
