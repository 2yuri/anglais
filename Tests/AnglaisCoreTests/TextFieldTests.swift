import XCTest
@testable import AnglaisCore

final class TextFieldTests: XCTestCase {
    private func field(_ role: String, writable: Bool = false, inEditor: Bool = false, selected: Int? = nil) -> TextField {
        TextField(role: role, isWritable: writable, isInsideEditor: inEditor, selectedLength: selected)
    }

    func testWritableFieldWithItsOwnSelection() {
        XCTAssertTrue(TextField.canReplaceSelection(focused: field("AXTextArea", writable: true, selected: 9), underPointer: nil))
        XCTAssertFalse(TextField.canReplaceSelection(focused: field("AXTextArea", selected: 9), underPointer: nil))
    }

    // What a real chat app reported, for a received message and for the box being typed in.
    func testChatApp() {
        let message = field("AXStaticText"), composer = field("AXStaticText", inEditor: true)
        let focusedComposer = field("AXTextArea", writable: true, inEditor: true, selected: 0)
        XCTAssertFalse(TextField.canReplaceSelection(focused: nil, underPointer: message))
        XCTAssertFalse(TextField.canReplaceSelection(focused: focusedComposer, underPointer: message))
        XCTAssertFalse(TextField.canReplaceSelection(focused: field("AXRow"), underPointer: field("AXGroup")))
        XCTAssertTrue(TextField.canReplaceSelection(focused: nil, underPointer: composer))
        XCTAssertTrue(TextField.canReplaceSelection(focused: focusedComposer, underPointer: composer))
    }

    func testNoProofMeansReadOnly() {
        XCTAssertFalse(TextField.canReplaceSelection(focused: nil, underPointer: nil))
        XCTAssertFalse(TextField.canReplaceSelection(focused: field("AXUnknown"), underPointer: nil))
    }

    func testOnlyRealSentencesGetTheTypingIcon() {
        XCTAssertFalse(TextField.isWorthReviewing("hi there "))
        XCTAssertTrue(TextField.isWorthReviewing("can we talk"))
        XCTAssertFalse(TextField.isWorthReviewing(String(repeating: "a b c ", count: 3_000)))
    }
}
