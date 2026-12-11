import Foundation

// 0.29: desk setups — one word puts the desk in place (iPad screen, its side, brightness, apps and where their windows go).
// Typed "desk" in the bar lists them; shared through iCloud like snippets and keys.

public struct DeskSetup: Codable, Identifiable, Equatable, SyncRecord {
    public enum IPad: String, Codable, CaseIterable { case leave, extended, mirrored, off
        public var words: String {
            switch self {
            case .leave: return "Leave as it is"
            case .extended: return "Extended screen"
            case .mirrored: return "Shows the Mac screen"
            case .off: return "Off"
            }
        }
    }
    public enum Side: String, Codable, CaseIterable { case leave, left, right
        public var words: String { self == .leave ? "Leave as it is" : self == .left ? "Left of the Mac" : "Right of the Mac" }
    }
    public struct App: Codable, Equatable, Identifiable {
        public var path: String
        /// true = its windows go to the iPad (only when the iPad is an extended screen).
        public var onIPad: Bool
        public var id: String { path }
        public init(path: String, onIPad: Bool = false) { self.path = path; self.onIPad = onIPad }
        public var name: String { ((path as NSString).lastPathComponent as NSString).deletingPathExtension }
    }

    public var id: String
    public var name: String
    public var iPad: IPad
    public var side: Side
    /// 0...100; nil = leave the brightness alone.
    public var brightness: Int?
    public var apps: [App]
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, name: String, iPad: IPad = .extended, side: Side = .leave,
                brightness: Int? = nil, apps: [App] = []) {
        self.id = id; self.name = name; self.iPad = iPad; self.side = side; self.brightness = brightness; self.apps = apps
    }

    enum CodingKeys: String, CodingKey { case id, name, iPad, side, brightness, apps, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, UUID().uuidString)
        name = try c.get(.name, "Desk")
        iPad = (try? c.decodeIfPresent(IPad.self, forKey: .iPad)) ?? .leave
        side = (try? c.decodeIfPresent(Side.self, forKey: .side)) ?? .leave
        brightness = try c.decodeIfPresent(Int.self, forKey: .brightness)
        apps = try c.get(.apps, [])
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }

    /// The bar line: "Desk: Work".
    public var title: String { "Desk: \(name)" }

    /// What it will do, short: "iPad extended, right · brightness 60 % · 3 apps (1 on the iPad)".
    public var summary: String {
        var parts: [String] = []
        switch iPad {
        case .leave: break
        case .off: parts.append("iPad off")
        case .mirrored: parts.append("iPad shows the Mac screen")
        case .extended: parts.append(side == .leave ? "iPad extended" : "iPad extended, \(side == .left ? "left" : "right")")
        }
        if let b = brightness { parts.append("brightness \(b) %") }
        if !apps.isEmpty {
            let onPad = iPad == .extended ? apps.filter(\.onIPad).count : 0
            parts.append("\(apps.count) app\(apps.count == 1 ? "" : "s")" + (onPad > 0 ? " (\(onPad) on the iPad)" : ""))
        }
        return parts.isEmpty ? "Does nothing yet — edit it in Settings › Desk setups" : parts.joined(separator: " · ")
    }

    /// The bar line for this setup.
    public var candidate: Candidate {
        Candidate(id: "desk:\(id)", kind: .command, title: title, detail: summary, keyword: "desk")
    }

    /// The line that opens Settings › Desk setups for a new one.
    public static let newLine = Candidate(id: "desk:new", kind: .command, title: "New desk setup", detail: "Settings › Desk setups", keyword: "desk")

    /// An example the page offers when there is none yet.
    public static func starter() -> DeskSetup { DeskSetup(name: "Desk", iPad: .extended, side: .right) }
}

// MARK: Brightness typed in the bar ("bright 40")

public enum BrightnessAsk {
    /// "bright 40", "brightness 40 %", "bri 75" → 40 / 75; out of 0...100 or no number → nil.
    public static func level(from typed: String) -> Int? {
        let words = Match.plain(typed).trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "%", with: " ").split(separator: " ").map(String.init)
        guard words.count == 2, words[0].count >= 3, "brightness".hasPrefix(words[0]),
              let n = Int(words[1]), (0...100).contains(n) else { return nil }
        return n
    }
    /// The word alone: "bri", "bright", "brightness" — the bar shows a hint.
    public static func asked(_ typed: String) -> Bool {
        let w = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        return w.count >= 3 && "brightness".hasPrefix(w)
    }
}
