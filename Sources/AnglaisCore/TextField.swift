/// What accessibility says about an element on screen, reduced to whether you can type in it.
public struct TextField: Sendable {
    let role: String
    let isWritable: Bool
    let isInsideEditor: Bool
    let selectedLength: Int?

    public init(role: String, isWritable: Bool, isInsideEditor: Bool, selectedLength: Int? = nil) {
        self.role = role
        self.isWritable = isWritable
        self.isInsideEditor = isInsideEditor
        self.selectedLength = selectedLength
    }

    /// For the diagnostic log.
    public var summary: String { "\(role)/writable:\(isWritable)/editor:\(isInsideEditor)/selected:\(selectedLength.map(String.init) ?? "nil")" }

    public var acceptsTyping: Bool {
        isInsideEditor || (isWritable && ["AXTextField", "AXTextArea", "AXComboBox"].contains(role))
    }

    /// Whether a selection can be replaced. It takes proof: without any, the text counts as read-only.
    /// `underPointer` is what the selection drag started on, nil for keyboard selections.
    public static func canReplaceSelection(focused: TextField?, underPointer: TextField?) -> Bool {
        if let focused, let length = focused.selectedLength, length > 0 { return focused.acceptsTyping }
        // Focus alone proves nothing here: a chat box keeps it while someone else's message is selected.
        if let underPointer { return underPointer.acceptsTyping }
        guard let focused, focused.selectedLength == nil else { return false }
        return focused.acceptsTyping
    }

    /// Chat boxes and other places made for writing, as opposed to a line for a name, a search or an address.
    public var isForWriting: Bool { role == "AXTextArea" }

    /// Whether there is enough text to help with. Chat messages are short, so one word will do where people write;
    /// in a single-line field it takes a sentence, which keeps searches and addresses out.
    public static func isWorthReviewing(_ text: String, isForWriting: Bool = true) -> Bool {
        guard text.count <= OpenAIClient.maxCharacters else { return false }
        return isForWriting
            ? text.filter(\.isLetter).count >= 3
            : text.split(whereSeparator: \.isWhitespace).count >= 3
    }
}
