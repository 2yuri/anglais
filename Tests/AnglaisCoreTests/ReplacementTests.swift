import XCTest
import AnglaisCore

final class ReplacementTests: XCTestCase {
    private func apply(_ changes: [Replacement], to text: String) -> String {
        let result = NSMutableString(string: text)
        for change in changes.reversed() { result.replaceCharacters(in: change.range, with: change.text) }
        return result as String
    }

    func testTouchesOnlyTheWordsThatChanged() {
        let old = "Hi @Sarah, can you explain me the contract? I recieve it."
        let changes = Replacement.between(old, "Hi @Sarah, can you explain to me the contract? I received it.")
        XCTAssertEqual(changes.map { (old as NSString).substring(with: $0.range) }, ["n", "ieve"])
        XCTAssertEqual(changes.map(\.text), ["n to", "eived"])
    }

    func testLeavesMentionsWhole() {
        let old = "Hi @Sarah can we talk"
        let changes = Replacement.between(old, "Hi @Sarah when can we talk")
        XCTAssertEqual(changes.map { (old as NSString).substring(with: $0.range) }, ["c"])
    }

    func testLandmarkStaysOnTheLine() {
        let old = "first line\nI have a error here\nlast"
        let change = Replacement.between(old, "first line\nI have an error here\nlast")[0]
        XCTAssertEqual((old as NSString).substring(with: change.landmark(in: old)), "I have a error her")
    }

    func testSameTextNeedsNothing() {
        XCTAssertTrue(Replacement.between("all good 👍", "all good 👍").isEmpty)
    }

    func testAlwaysProducesTheNewTextFromSelectableRanges() {
        let pool = ["a", "the ", "👍", "word", "word,", "\n", "  ", "é", "to", "x."]
        var random = SystemRandomNumberGenerator()
        for _ in 0..<3_000 {
            func text() -> String { (0..<Int.random(in: 1...9, using: &random)).map { _ in pool.randomElement()! + (Bool.random() ? " " : "") }.joined() }
            let old = text(), new = text()
            let changes = Replacement.between(old, new)
            XCTAssertEqual(apply(changes, to: old), new, "\(old.debugDescription) -> \(new.debugDescription)")
            XCTAssertTrue(changes.allSatisfy { $0.range.length > 0 })
            for (one, next) in zip(changes, changes.dropFirst()) { XCTAssertLessThanOrEqual(NSMaxRange(one.range), next.range.location) }
        }
    }
}
