import XCTest
import AnglaisCore

final class PausesTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    func testPauseInOneAppLeavesTheOthersOn() {
        var pauses = Pauses()
        pauses.pause("chat", at: now)
        XCTAssertEqual(pauses.end(for: "chat", at: now), now + 1_800)
        XCTAssertNil(pauses.end(for: "mail", at: now))
        XCTAssertNil(pauses.end(at: now))
    }

    func testPauseEverywhereEndsByItself() {
        var pauses = Pauses()
        pauses.pause(at: now)
        XCTAssertNotNil(pauses.end(for: "chat", at: now + 1_799))
        XCTAssertNil(pauses.end(for: "chat", at: now + 1_800))
    }

    func testTheLongerPauseWins() {
        var pauses = Pauses()
        pauses.pause(at: now)
        pauses.pause("chat", at: now + 600)
        XCTAssertEqual(pauses.end(for: "chat", at: now + 700), now + 2_400)
    }

    func testResume() {
        var pauses = Pauses()
        pauses.pause(at: now)
        pauses.pause("chat", at: now)
        pauses.pause("mail", at: now)
        pauses.resume("chat")
        XCTAssertNil(pauses.end(for: "chat", at: now))
        XCTAssertNotNil(pauses.end(for: "mail", at: now))
    }

    func testSurvivesARestart() throws {
        var pauses = Pauses()
        pauses.pause("chat", at: now)
        XCTAssertEqual(try JSONDecoder().decode(Pauses.self, from: JSONEncoder().encode(pauses)), pauses)
    }
}
