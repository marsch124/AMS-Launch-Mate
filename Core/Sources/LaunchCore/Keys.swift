import Foundation

// What 0.4 adds: a key of its own for any app, link, folder, web address or Apple Shortcut; the Hyper key
// on Caps Lock; Apple Shortcuts in the bar.

// MARK: A key of its own

/// One key that opens one thing, from anywhere on the Mac.
public struct OwnKey: Codable, Identifiable, Equatable {
    public enum Kind: String, Codable, CaseIterable {
        /// `target` = the app's place ("/Applications/Safari.app").
        case app
        /// `target` = the id of one of the user's links.
        case link
        /// `target` = a folder or file ("/Users/…/Folder", "~/Documents").
        case place
        /// `target` = a web address or a page inside an app ("https://…", "amspara://capture").
        case web
        /// `target` = the Apple Shortcut's name.
        case shortcut

        public var word: String {
            switch self {
            case .app: return "App"
            case .link: return "Link"
            case .place: return "Folder or file"
            case .web: return "Web address"
            case .shortcut: return "Apple Shortcut"
            }
        }
        /// Apple's symbol for the kind.
        public var symbol: String {
            switch self {
            case .app: return "app"
            case .link: return "link"
            case .place: return "folder"
            case .web: return "globe"
            case .shortcut: return "square.2.layers.3d"
            }
        }
    }

    public var id: String
    public var kind: Kind
    public var target: String
    /// What the list and the card show ("Safari"). For a link the link's own name is shown instead.
    public var name: String
    /// nil = no key chosen yet.
    public var key: HotKey?
    /// The key's cap as shown ("C", "F5", "Space").
    public var letter: String
    /// Spoken when the key runs (0.24). Empty = silent.
    public var say: String = ""
    /// 0.46: its own SF Symbol in Keys and on the Hyper card; "" = by its kind.
    public var symbol: String = ""
    /// The icon shown: its own, else its kind's.
    public var icon: String { TimerPlan.isSymbolName(symbol) ? symbol : kind.symbol }
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, kind: Kind, target: String, name: String, key: HotKey? = nil,
                letter: String = "", removedAt: Date? = nil, changedAt: Date? = nil) {
        self.id = id; self.kind = kind; self.target = target; self.name = name; self.key = key; self.letter = letter
        self.removedAt = removedAt; self.changedAt = changedAt
    }

    enum CodingKeys: String, CodingKey { case id, kind, target, name, key, letter, say, symbol, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = try c.get(.kind, .app)
        target = try c.get(.target, "")
        name = try c.get(.name, "")
        key = try c.decodeIfPresent(HotKey.self, forKey: .key)
        letter = try c.get(.letter, "")
        say = try c.get(.say, "")
        symbol = try c.get(.symbol, "")
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }

    /// "⌃⌥C", "Hyper C", or "No key".
    public var keyText: String { key.map { $0.text(letter: letter) } ?? "No key" }
}

extension OwnKey: SyncRecord {}

extension HotKey {
    /// ⌃ ⌥ ⇧ ⌘ together: what a held Caps Lock gives.
    public static let hyperModifiers = control | option | shift | command
    public var isHyper: Bool { modifiers & Self.hyperModifiers == Self.hyperModifiers }
}

public enum OwnKeys {
    /// What the line shows as the thing's name: a link's own name (it may have been renamed), else the saved one.
    public static func name(of key: OwnKey, in library: Library) -> String {
        if key.kind == .link, let link = library.links.first(where: { $0.id == key.target }) { return link.name }
        return key.name
    }

    /// A link key whose link is gone (removed or never there): the key can open nothing.
    public static func isBroken(_ key: OwnKey, in library: Library) -> Bool {
        key.kind == .link && !library.activeLinks.contains { $0.id == key.target }
    }

    /// The same key is in use inside Launch Mate already: the name of what has it. nil = free.
    /// `picker` is the snippet picker's key.
    public static func clash(of key: OwnKey, in library: Library, picker: HotKey?) -> String? {
        guard let k = key.key else { return nil }
        if let picker, picker == k { return "The snippet picker" }
        return library.activeKeys.first { $0.id != key.id && $0.key == k }.map { name(of: $0, in: library) }
    }

    /// The card: every key that works, Hyper keys first, then by the key's cap.
    public static func card(_ library: Library) -> [OwnKey] {
        library.activeKeys.filter { $0.key != nil && !isBroken($0, in: library) }.sorted { a, b in
            let ha = a.key?.isHyper ?? false, hb = b.key?.isHyper ?? false
            if ha != hb { return ha }
            if a.letter != b.letter { return a.letter.localizedStandardCompare(b.letter) == .orderedAscending }
            return (a.key?.modifiers ?? 0) < (b.key?.modifiers ?? 0)
        }
    }
}

/// The words on a key cap, for keys that have no letter of their own.
public enum KeyNames {
    private static let special: [Int: String] = [
        49: "Space", 36: "Return", 48: "Tab", 51: "Delete", 117: "Fwd Delete", 53: "Esc",
        123: "←", 124: "→", 125: "↓", 126: "↑", 115: "Home", 119: "End", 116: "Page Up", 121: "Page Down",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
        109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
        79: "F18", 80: "F19", 90: "F20",
    ]

    /// `characters` = what the key writes without modifier keys ("c"). "" = a key that cannot be shown.
    public static func cap(keyCode: Int, characters: String?) -> String {
        if let word = special[keyCode] { return word }
        let t = (characters ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = t.first, first.isLetter || first.isNumber || first.isPunctuation || first.isSymbol else { return "" }
        return String(first).uppercased()
    }
}

// MARK: The Hyper key on Caps Lock

/// Caps Lock arrives as F18 (the Mac's own key remapping). Held with another key it is Hyper (⌃⌥⇧⌘);
/// tapped alone and let go quickly it is Escape.
public struct HyperKey {
    /// The longest a lone press may last to count as a tap (seconds).
    public var tapMax: Double
    /// After this long alone the card of keys shows (seconds).
    public var cardAfter: Double

    private var downAt: Double?
    private var used = false

    public init(tapMax: Double = 0.3, cardAfter: Double = 1.0) { self.tapMax = tapMax; self.cardAfter = cardAfter }

    public var isDown: Bool { downAt != nil }
    /// True while Hyper is held and no other key was pressed with it yet.
    public var isAlone: Bool { downAt != nil && !used }

    /// The Hyper key went down (a held key repeating changes nothing).
    public mutating func down(at time: Double) {
        if downAt == nil { downAt = time; used = false }
    }

    /// Another key was pressed while Hyper is held.
    public mutating func otherKey() { if downAt != nil { used = true } }

    /// The Hyper key was let go. True = it was a short tap by itself: Escape.
    public mutating func up(at time: Double) -> Bool {
        defer { downAt = nil; used = false }
        guard let start = downAt, !used else { return false }
        return time - start <= tapMax
    }

    /// Something went wrong (the key watcher was paused): forget the held key.
    public mutating func reset() { downAt = nil; used = false }
}

/// The Mac's own key remapping (`hidutil property … UserKeyMapping`): Caps Lock → F18. Other tools' remappings
/// are kept as they are.
public enum HyperMapping {
    public static let capsLock = 0x7_0000_0039
    public static let f18 = 0x7_0000_006D

    public struct Pair: Equatable {
        public var from: Int
        public var to: Int
        public init(from: Int, to: Int) { self.from = from; self.to = to }
    }

    /// What `hidutil property --get UserKeyMapping` prints: "(null)" or a list of
    /// `HIDKeyboardModifierMappingSrc = …; HIDKeyboardModifierMappingDst = …;` blocks.
    public static func parse(_ text: String) -> [Pair] {
        var pairs: [Pair] = []
        for block in text.components(separatedBy: "}") {
            guard let from = number(after: "HIDKeyboardModifierMappingSrc", in: block),
                  let to = number(after: "HIDKeyboardModifierMappingDst", in: block) else { continue }
            pairs.append(Pair(from: from, to: to))
        }
        return pairs
    }

    private static func number(after key: String, in text: String) -> Int? {
        guard let r = text.range(of: key) else { return nil }
        let digits = text[r.upperBound...].drop { !$0.isNumber }.prefix { $0.isNumber || $0 == "x" || $0.isHexDigit }
        let s = String(digits)
        if s.lowercased().hasPrefix("0x") { return Int(s.dropFirst(2), radix: 16) }
        return Int(s)
    }

    public enum State: Equatable {
        /// Caps Lock is Caps Lock.
        case off
        /// Caps Lock → F18: ours.
        case on
        /// Another tool changed Caps Lock into something else: left alone.
        case takenByOther
    }

    public static func state(_ pairs: [Pair]) -> State {
        guard let caps = pairs.first(where: { $0.from == capsLock }) else { return .off }
        return caps.to == f18 ? .on : .takenByOther
    }

    /// The list to set for Hyper on or off. nil = nothing to change (it is so already, or another tool has
    /// Caps Lock: never written over).
    public static func change(_ pairs: [Pair], on: Bool) -> [Pair]? {
        switch (state(pairs), on) {
        case (.takenByOther, _), (.on, true), (.off, false): return nil
        case (.off, true): return pairs + [Pair(from: capsLock, to: f18)]
        case (.on, false): return pairs.filter { $0.from != capsLock }
        }
    }

    /// The words for `hidutil property --set`.
    public static func json(_ pairs: [Pair]) -> String {
        let items = pairs.map { "{\"HIDKeyboardModifierMappingSrc\":\($0.from),\"HIDKeyboardModifierMappingDst\":\($0.to)}" }
        return "{\"UserKeyMapping\":[" + items.joined(separator: ",") + "]}"
    }
}

// MARK: Apple Shortcuts

public enum Shortcuts {
    /// `shortcuts list` prints one name per line.
    public static func parse(list text: String) -> [String] {
        var seen = Set<String>()
        return text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    public static func candidate(_ name: String) -> Candidate {
        Candidate(id: "shortcut:\(name)", kind: .command, title: name, detail: "Apple Shortcut", also: ["shortcut"])
    }

    /// The Shortcut's name of a line in the bar; nil = the line is something else.
    public static func name(of candidate: Candidate) -> String? {
        candidate.id.hasPrefix("shortcut:") ? String(candidate.id.dropFirst("shortcut:".count)) : nil
    }

    /// The link that opens the Shortcut in the Shortcuts app, to change it.
    public static func editLink(_ name: String) -> String? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?#/")
        return name.addingPercentEncoding(withAllowedCharacters: allowed).map { "shortcuts://open-shortcut?name=\($0)" }
    }
}
