import XCTest
@testable import AnglaisCore

final class PhraseTests: XCTestCase {
    override func tearDown() { Phrase.language = "en" }

    func testEveryPhraseExistsInEveryLanguageWithTheSameBlanks() {
        for phrase in Phrase.allCases {
            XCTAssertEqual(phrase.versions.count, Phrase.languages.count, "\(phrase)")
            XCTAssertFalse(phrase.versions.contains(""), "\(phrase)")
            XCTAssertEqual(Set(phrase.versions.map { $0.components(separatedBy: "%@").count }).count, 1, "\(phrase)")
        }
    }

    func testFollowsTheChosenLanguage() {
        Phrase.language = "de"
        XCTAssertEqual(Phrase.apply.text("2"), "2 anwenden")
        XCTAssertEqual(Language.with(id: "en").name, "Englisch")
        XCTAssertTrue(Prompt.review(explainIn: .forExplanations).contains("reason in German"))
        XCTAssertEqual(Language.ownName("es"), "Español")
    }
}
