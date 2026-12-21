import XCTest
import AnglaisCore

final class LiveReviewTests: XCTestCase {
    private let recieve = Edit(before: "recieve", after: "received", kind: .error, why: "")
    private let doubts = Edit(before: "doubts", after: "questions", kind: .improvement, why: "")

    func testOnlyNewLinesAreSent() {
        var live = LiveReview()
        let first = "I recieve the contract"
        XCTAssertEqual(live.unreviewed(in: first + "\nok"), [first])
        live.store([recieve], for: first)
        XCTAssertEqual(live.unreviewed(in: first + " \n\nand I have doubts"), ["and I have doubts"])
    }

    func testMarksPointAtTheRightPlace() {
        var live = LiveReview()
        live.store([recieve], for: "I recieve the contract")
        live.store([doubts], for: "and I have doubts")
        let text = "Oi 👍\nI recieve the contract\nand I have doubts"
        XCTAssertEqual(live.marks(in: text).map { (text as NSString).substring(with: $0.range) }, ["recieve", "doubts"])
    }

    func testMarksStayWhileTheLineGrowsAndGoWhenTheWordIsFixed() {
        var live = LiveReview()
        live.store([recieve], for: "I recieve the contract")
        _ = live.marks(in: "I recieve the contract")
        XCTAssertEqual(live.marks(in: "I recieve the contract yester").count, 1)
        XCTAssertTrue(live.marks(in: "I received the contract yester").isEmpty)
    }

    func testAcceptingKeepsTheOtherMarksWithoutANewCall() {
        var live = LiveReview()
        let text = "hello\nI recieve it with doubts"
        live.store([recieve, doubts], for: "I recieve it with doubts")
        let mark = live.marks(in: text)[0]
        let fixed = live.text(accepting: mark, in: text)
        XCTAssertEqual(fixed, "hello\nI received it with doubts")
        live.accepted(mark, in: text)
        XCTAssertTrue(live.unreviewed(in: fixed).isEmpty)
        XCTAssertEqual(live.marks(in: fixed).map(\.edit), [doubts])
        XCTAssertEqual(live.review(of: fixed)?.items.count, 1)
    }

    func testIgnoredStaysIgnored() {
        var live = LiveReview()
        live.store([doubts], for: "and I have doubts")
        live.ignore(doubts)
        XCTAssertTrue(live.marks(in: "and I have doubts").isEmpty)
    }
}
