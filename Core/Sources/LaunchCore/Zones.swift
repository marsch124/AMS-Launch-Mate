import Foundation

/// Every place the Mac knows as a time zone, found by the last part of its name (0.19): "Kuala Lumpur", "Dar es Salaam".
/// Capitals and accents are ignored. Used after the fixed list of cities in Calc.
public enum ZoneNames {
    static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespaces)
    }

    private static let table: [String: (String, String)] = {
        var t: [String: (String, String)] = [:]
        for id in TimeZone.knownTimeZoneIdentifiers.sorted() {
            guard let last = id.split(separator: "/").last, id.contains("/") else { continue }
            let name = last.replacingOccurrences(of: "_", with: " ")
            let key = fold(name)
            if t[key] == nil { t[key] = (name, id) }
        }
        return t
    }()

    public static func find(_ raw: String) -> (String, TimeZone)? {
        guard let (name, id) = table[fold(raw)], let tz = TimeZone(identifier: id) else { return nil }
        return (name, tz)
    }
}
