import Foundation
import NaturalLanguage

/// "sv thank you": a target language code and words, translated in the bar (0.19). The parsing and the language
/// guess live here; the translating itself is Apple's, in the app.
public enum Translate {
    public struct Ask: Equatable {
        public let target: String   // "sv", "en" or "de"
        public let text: String
        public var key: String { target + "|" + text }
    }

    public static let codes = ["sv", "en", "de"]

    /// The first word must be exactly sv, en or de, then a space, then at least one more word with a letter in it.
    public static func parse(_ typed: String) -> Ask? {
        guard typed.count <= 400, let space = typed.firstIndex(of: " ") else { return nil }
        let code = String(typed[..<space])
        guard codes.contains(code) else { return nil }
        let text = typed[typed.index(after: space)...].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.contains(where: { $0.isLetter }) else { return nil }
        return Ask(target: code, text: text)
    }

    public static func name(of code: String) -> String {
        switch code { case "sv": return "Swedish"; case "de": return "German"; default: return "English" }
    }

    /// Which of English, Swedish, German the words are in; nil when it cannot tell.
    public static func detect(_ text: String) -> String? {
        let r = NLLanguageRecognizer()
        r.languageConstraints = [.english, .swedish, .german]
        r.processString(text)
        return r.dominantLanguage?.rawValue
    }
}
