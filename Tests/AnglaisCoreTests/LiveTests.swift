import XCTest
import AnglaisCore

/// Calls the real API. Skipped unless OPENAI_API_KEY is set.
final class LiveTests: XCTestCase {
    private func client() throws -> OpenAIClient {
        guard let key = ProcessInfo.processInfo.environment["OPENAI_API_KEY"], !key.isEmpty else { throw XCTSkip("OPENAI_API_KEY not set") }
        return OpenAIClient(key: key)
    }

    func testReview() async throws {
        var review = try await client().review("I recieve the contract yesterday and I want to know if is possible to change it.")
        XCTAssertGreaterThanOrEqual(review.pendingCount(.error), 2)
        review.acceptAll()
        XCTAssertTrue(review.rendered().text.contains("it is possible"), review.rendered().text)
    }

    func testTranslateAndRewrite() async throws {
        let client = try client()
        async let translation = client.translate("Next week works for us.", to: .with(id: "pt"))
        async let rewrite = client.rewrite("This sentence have a error.")
        let (portuguese, english) = try await (translation, rewrite)
        XCTAssertTrue(portuguese.lowercased().contains("semana"), portuguese)
        XCTAssertTrue(english.contains("an error"), english)
    }

    func testWrongKeyIsReported() async throws {
        _ = try client()
        do { _ = try await OpenAIClient(key: "sk-wrong").rewrite("hi"); XCTFail() } catch { XCTAssertEqual(error as? ServiceError, .badKey) }
    }
}
