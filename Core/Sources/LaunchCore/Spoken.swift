import Foundation

/// Spoken confirmations (0.24): each snippet, link, web search and key may carry its own words.
public enum Spoken {
    /// The words to speak, or nil = stay silent (switch off, or nothing written).
    public static func words(_ say: String, isOn: Bool) -> String? {
        guard isOn else { return nil }
        let t = say.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : String(t.prefix(120))
    }
}
