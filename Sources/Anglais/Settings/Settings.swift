import AnglaisCore
import Foundation
import Security

enum Settings {
    private static let defaults = UserDefaults.standard

    static var showsIcon: Bool {
        get { defaults.object(forKey: "showsIcon") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "showsIcon") }
    }

    static var showsTypingIcon: Bool {
        get { defaults.object(forKey: "showsTypingIcon") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "showsTypingIcon") }
    }

    /// Off until asked for: it sends text without a click.
    static var highlightsWhileTyping: Bool {
        get { defaults.bool(forKey: "highlightsWhileTyping") }
        set { defaults.set(newValue, forKey: "highlightsWhileTyping") }
    }

    static var pauses: Pauses {
        get { defaults.data(forKey: "pauses").flatMap { try? JSONDecoder().decode(Pauses.self, from: $0) } ?? Pauses() }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "pauses") }
    }

    /// Bundle identifiers.
    static var blockedApps: [String] {
        get { defaults.stringArray(forKey: "blockedApps") ?? [] }
        set { defaults.set(newValue, forKey: "blockedApps") }
    }

    /// The interface language; nil follows the Mac.
    static var appLanguage: String? {
        get { defaults.string(forKey: "appLanguage") }
        set {
            defaults.set(newValue, forKey: "appLanguage")
            applyAppLanguage()
        }
    }

    static func applyAppLanguage() {
        Phrase.language = appLanguage.flatMap { Phrase.languages.contains($0) ? $0 : nil } ?? Phrase.systemLanguage
    }

    static var language: Language {
        get { .with(id: defaults.string(forKey: "language")) }
        set { defaults.set(newValue.id, forKey: "language") }
    }
}

/// The OpenAI key, kept only in the macOS Keychain.
enum KeyStore {
    private static let query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "com.yurimiguel.anglais",
        kSecAttrAccount: "openai-api-key",
    ]
    private static var cached: String?

    static func read() -> String {
        if let cached { return cached }
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query.merging([kSecReturnData: true]) { $1 } as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return "" }
        let key = String(decoding: data, as: UTF8.self)
        cached = key
        return key
    }

    @discardableResult
    static func save(_ key: String) -> Bool {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        cached = nil
        if key.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }
        let value: [CFString: Any] = [kSecValueData: Data(key.utf8)]
        var status = SecItemUpdate(query as CFDictionary, value as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(value) { $1 } as CFDictionary, nil)
        }
        return status == errSecSuccess
    }
}
