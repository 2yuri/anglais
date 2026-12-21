import Foundation
import NaturalLanguage

public struct Language: Identifiable, Hashable, Sendable {
    public let id: String
    public let flag: String
    let promptName: String

    public var name: String { Self.name(id, in: Phrase.language) }

    /// How a language calls itself, for picking the interface language.
    public static func ownName(_ id: String) -> String { name(id, in: id) }

    private static func name(_ id: String, in language: String) -> String {
        let name = Locale(identifier: language).localizedString(forLanguageCode: id) ?? id
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    static var forExplanations: Language { with(id: Phrase.language) }

    public static let all = [
        Language(id: "pt", flag: "🇧🇷", promptName: "Brazilian Portuguese"),
        Language(id: "en", flag: "🇺🇸", promptName: "American English"),
        Language(id: "es", flag: "🇪🇸", promptName: "Spanish"),
        Language(id: "fr", flag: "🇫🇷", promptName: "French"),
        Language(id: "de", flag: "🇩🇪", promptName: "German"),
        Language(id: "it", flag: "🇮🇹", promptName: "Italian"),
    ]

    /// The one with this id, or else the language of the interface.
    public static func with(id: String?) -> Language { all.first { $0.id == id } ?? all.first { $0.id == Phrase.language } ?? all[0] }

    /// Detected on the Mac, so it costs no tokens. Nil when the text gives too little to go on.
    public static func detect(_ text: String) -> (id: String, name: String)? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let (language, confidence) = recognizer.languageHypotheses(withMaximum: 1).first, confidence > 0.6 else { return nil }
        return (language.rawValue, name(language.rawValue, in: Phrase.language))
    }
}
