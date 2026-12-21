import XCTest
@testable import AnglaisCore

final class ReviewTests: XCTestCase {
    private func edit(_ before: String, _ after: String, _ kind: Edit.Kind = .error) -> Edit {
        Edit(before: before, after: after, kind: kind, why: "")
    }

    func testAcceptingShiftsTheMarksThatFollow() {
        var review = Review(original: "I recieve it if is possible 👍 ok", edits: [edit("recieve", "have received"), edit("if is", "if it is")])
        review.set(.accepted, for: 0)
        let (text, marks) = review.rendered()
        XCTAssertEqual(text, "I have received it if is possible 👍 ok")
        XCTAssertEqual((text as NSString).substring(with: marks[0].range), "if is")
        review.acceptAll()
        XCTAssertEqual(review.rendered().text, "I have received it if it is possible 👍 ok")
    }

    func testIgnoredEditKeepsTheOriginal() {
        var review = Review(original: "two doubts", edits: [edit("doubts", "questions", .improvement)])
        review.set(.ignored, for: 0)
        XCTAssertEqual(review.rendered().text, "two doubts")
        XCTAssertTrue(review.pending.isEmpty)
        XCTAssertEqual(review.acceptedCount, 0)
    }

    func testShortWordIsNotMatchedInsideAnother() {
        var review = Review(original: "I have a error", edits: [edit("a", "an")])
        review.acceptAll()
        XCTAssertEqual(review.rendered().text, "I have an error")
    }

    func testRepeatedWordsMatchInOrder() {
        let review = Review(original: "teh cat and teh dog", edits: [edit("teh", "the"), edit("teh", "the")])
        XCTAssertEqual(review.items.map(\.range.location), [0, 12])
    }

    func testOutOfOrderEditIsStillFoundAndSorted() {
        var review = Review(original: "one twoo thre", edits: [edit("thre", "three"), edit("twoo", "two")])
        review.acceptAll()
        XCTAssertEqual(review.rendered().text, "one two three")
    }

    func testPunctuationNeverReplacesAWord() {
        for (before, after, text, expected) in [
            ("friend", ",", "Hi friend how are you", "Hi friend, how are you"),
            ("friend ", ", ", "Hi friend how are you", "Hi friend, how are you"),
            ("you.", "?", "How are you.", "How are you?"),
            ("friend how", ", how", "Hi friend how are you", "Hi friend, how are you"),
            ("friend", "friend,", "Hi friend, how are you", "Hi friend, how are you"),
            ("so", ", so", "it rained so we left", "it rained, so we left"),
            ("Qué", "¿", "Qué tal?", "¿Qué tal?"),
            (" -", ",", "yes - no", "yes, no"),
            ("about ", "", "discuss about it", "discuss it"),
        ] {
            var review = Review(original: text, edits: [edit(before, after)])
            review.acceptAll()
            XCTAssertEqual(review.rendered().text, expected)
        }
    }

    func testLeftoversFromTheModelAreCleaned() {
        let review = Review(original: "Oi amigo tudo bem", edits: [edit("amigo", "amigo,},{"), edit("tudo", "tudo\u{200C} "), edit("bem", "bem? ")])
        XCTAssertEqual(review.items.map(\.edit.after), ["bem?"])
        XCTAssertEqual(Review(original: "use {a} here", edits: [edit("{a}", "{b}")]).items.count, 1)
    }

    func testWholeSentenceInsteadOfAWordDoesNotRepeatText() {
        for (before, after, text, expected) in [
            ("report", "Can you send me the report?", "Can you send me the report", "Can you send me the report?"),
            ("Hi", "Hi, friend how", "Hi friend how are you", "Hi, friend how are you"),
            ("are", "how are you", "Hi how are you", "Hi how are you"),
            ("explain me", "explain to me", "can you explain me it", "can you explain to me it"),
        ] {
            var review = Review(original: text, edits: [edit(before, after)])
            review.acceptAll()
            XCTAssertEqual(review.rendered().text, expected)
        }
    }

    func testPunctuationInAPhraseIsMarkedWordByWord() {
        var review = Review(original: "Thanks John I will call you, you know", edits: [
            edit("Thanks John", "Thanks, John"), edit("John I", "John, I"), edit("you know", "you know."),
        ])
        XCTAssertEqual(review.items.map(\.edit.after), ["Thanks,", "John,", "know."])
        XCTAssertEqual(review.items.last?.edit.kind, .improvement)
        review.acceptAll()
        XCTAssertEqual(review.rendered().text, "Thanks, John, I will call you, you know.")

        var whole = Review(original: "hi friend how are you", edits: [edit("hi friend how are you", "Hi friend, how are you?")])
        XCTAssertEqual(whole.items.count, 3)
        whole.acceptAll()
        XCTAssertEqual(whole.rendered().text, "Hi friend, how are you?")
    }

    func testAddingACommaDoesNotDropTheNextWord() {
        for (before, after, expected) in [("Yes I", "Yes,", "Yes, I agree"), ("Yes I", "Yes, I", "Yes, I agree")] {
            var review = Review(original: "Yes I agree", edits: [edit(before, after)])
            review.acceptAll()
            XCTAssertEqual(review.rendered().text, expected)
        }
        var shorter = Review(original: "we discuss about it", edits: [edit("discuss about", "discuss")])
        shorter.acceptAll()
        XCTAssertEqual(shorter.rendered().text, "we discuss it")
    }

    func testNeverOffersToDeleteWhatWasWritten() {
        for before in ["Because when I was", "when I was", "Because when I was "] {
            XCTAssertTrue(Review(original: "Because when I was ", edits: [edit(before, "")]).items.isEmpty, before)
        }
        XCTAssertEqual(Review(original: "the the cat sat", edits: [edit("the ", "")]).items.count, 1)
    }

    func testLateEditsKeepWhatWasAlreadyDecided() {
        var review = Review(original: "one twoo thre", edits: [edit("thre", "three")])
        review.set(.accepted, for: 0)
        review.add(edit("twoo", "two"))
        XCTAssertEqual(review.items.map(\.status), [.pending, .accepted])
        XCTAssertEqual(review.rendered().text, "one twoo three")
    }

    func testUnknownOverlappingAndNoOpEditsAreDropped() {
        let review = Review(original: "explain me this", edits: [edit("explain me", "explain to me"), edit("me", "us"), edit("nope", "yes"), edit("this", "this")])
        XCTAssertEqual(review.items.count, 1)
    }

    func testBlankEdgesSurvive() {
        let text = SelectedText("\n  Olá mundo \r\n")
        XCTAssertEqual(text.body, "Olá mundo")
        XCTAssertEqual(text.wrapping("Oi"), "\n  Oi \r\n")
        XCTAssertEqual(SelectedText("  \n").body, "")
    }
}

final class LanguageTests: XCTestCase {
    func testDetectsLanguageOnTheMac() {
        XCTAssertEqual(Language.detect("Thanks for reaching out about the contract.")?.id, "en")
        XCTAssertEqual(Language.detect("Agradeço o contato, a próxima semana funciona.")?.name, "Portuguese")
        XCTAssertEqual(Language.with(id: "xx").id, "en")
    }
}

final class ClientTests: XCTestCase {
    func testReadsTheStream() {
        XCTAssertEqual(OpenAIClient.event(#"data: {"type":"response.output_text.delta","delta":"oi \"x\""}"#), .delta("oi \"x\""))
        XCTAssertEqual(OpenAIClient.event(#"data: {"type":"response.completed","response":{}}"#), .completed)
        XCTAssertEqual(OpenAIClient.event(#"data: {"type":"response.incomplete"}"#), .failed)
        XCTAssertEqual(OpenAIClient.event("event: response.created"), .other)
    }

    func testErrorsAreToldApart() {
        let cases: [(Int, String, ServiceError)] = [
            (401, "invalid_api_key", .badKey), (429, "insufficient_quota", .noCredit),
            (429, "rate_limit_exceeded", .busy), (500, "x", .server(500)),
        ]
        for (status, code, expected) in cases {
            XCTAssertEqual(OpenAIClient.failure(Data(#"{"error":{"code":"\#(code)"}}"#.utf8), status: status), expected)
        }
    }

    func testEditsComeOutAsSoonAsTheyAreWritten() {
        let json = #"{"edits":[{"b":"a } \" {","a":"é 👍","k":"err","w":"x"},{"b":"c","a":"","k":"imp","w":"y"}]}"#
        for size in [1, 3, 7, 500] {
            var parser = EditParser(), edits: [Edit] = [], rest = Substring(json)
            while !rest.isEmpty {
                edits += parser.feed(String(rest.prefix(size)))
                rest = rest.dropFirst(size)
            }
            XCTAssertEqual(edits, [Edit(before: "a } \" {", after: "é 👍", kind: .error, why: "x"), Edit(before: "c", after: "", kind: .improvement, why: "y")])
        }
        var parser = EditParser()
        XCTAssertEqual(parser.feed(String(json.prefix(60))).count, 1)
    }

    func testRequestDoesNotStoreTheText() throws {
        let request = try OpenAIClient(key: "k").request(Prompt.review(explainIn: .with(id: "pt")), text: "hi", format: Prompt.editsFormat)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["store"] as? Bool, false)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer k")
    }

    func testNothingIsWrittenToDisk() {
        let configuration = OpenAIClient(key: "k").session.configuration
        XCTAssertNil(configuration.urlCache)
        XCTAssertNil(configuration.httpCookieStorage)
        XCTAssertNil(configuration.urlCredentialStorage)
    }

    func testMissingKeyAndLongTextNeverReachTheNetwork() async {
        for (key, text, expected) in [("", "hi", ServiceError.missingKey), ("k", String(repeating: "a", count: 12_001), .tooLong)] {
            do { _ = try await OpenAIClient(key: key).rewrite(text); XCTFail() } catch { XCTAssertEqual(error as? ServiceError, expected) }
        }
    }
}
