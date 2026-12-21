import Foundation

// Everything the user owns in AMS Launch Mate: snippet groups, snippets, links, short names for apps and the
// apps where snippets stay off. Nothing is ever deleted: a removed thing gets `removedAt` and can be brought back.

/// The colours a group can have (never teal).
public enum GroupColour {
    public static let names = ["violet", "magenta", "blue", "orange", "green", "red", "amber", "indigo", "pink", "brown"]
    /// The colour for the n-th new group.
    public static func next(after used: [String]) -> String {
        names.first { !used.contains($0) } ?? names[used.count % names.count]
    }
}

public struct SnippetGroup: Codable, Identifiable, Equatable {
    public var id: String
    public var name: String
    public var colour: String
    /// Typed before / after every keyword of the group ("!!" + "cmd").
    public var prefix: String
    public var suffix: String
    /// Off = none of its snippets expands while typing (they can still be found in the bar).
    public var isOn: Bool
    public var removedAt: Date?
    /// When it last changed (for merging two Macs' files). nil = from before 0.3.
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, name: String, colour: String, prefix: String = "", suffix: String = "",
                isOn: Bool = true, removedAt: Date? = nil, changedAt: Date? = nil) {
        self.id = id; self.name = name; self.colour = colour; self.prefix = prefix; self.suffix = suffix
        self.isOn = isOn; self.removedAt = removedAt; self.changedAt = changedAt
    }

    enum CodingKeys: String, CodingKey { case id, name, colour, prefix, suffix, isOn, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.get(.name, "")
        colour = try c.get(.colour, GroupColour.names[0])
        prefix = try c.get(.prefix, "")
        suffix = try c.get(.suffix, "")
        isOn = try c.get(.isOn, true)
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }
}

public struct Snippet: Codable, Identifiable, Equatable {
    public var id: String
    public var groupID: String
    public var name: String
    /// What is typed, without the group's prefix and suffix. Empty = only found in the bar.
    public var keyword: String
    /// The text, with placeholders: {date} {time} {datetime} {date:long} {date +1d} {clipboard} {cursor} {ask:Name}.
    public var text: String
    /// False = never expands while typing, only from the bar.
    public var auto: Bool
    /// Spoken when it is done (0.24). Empty = silent.
    public var say: String = ""
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, groupID: String, name: String, keyword: String, text: String,
                auto: Bool = true, removedAt: Date? = nil, changedAt: Date? = nil) {
        self.id = id; self.groupID = groupID; self.name = name; self.keyword = keyword; self.text = text
        self.auto = auto; self.removedAt = removedAt; self.changedAt = changedAt
    }

    enum CodingKeys: String, CodingKey { case id, groupID, name, keyword, text, auto, say, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        groupID = try c.get(.groupID, "")
        name = try c.get(.name, "")
        keyword = try c.get(.keyword, "")
        text = try c.get(.text, "")
        auto = try c.get(.auto, true)
        say = try c.get(.say, "")
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }
}

/// A web page, a page inside an app (amspara://capture) or a folder or file on the Mac.
public struct Link: Codable, Identifiable, Equatable {
    public var id: String
    public var name: String
    /// A short name typed in the bar ("st"). May be empty.
    public var keyword: String
    /// "https://…", "amspara://capture" or "/Users/…/Folder".
    public var target: String
    /// Spoken when it opens (0.24). Empty = silent.
    public var say: String = ""
    /// 0.46: its own SF Symbol in the bar and lists; "" = by its kind (globe, folder, app page).
    public var symbol: String = ""
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, name: String, keyword: String = "", target: String, removedAt: Date? = nil, changedAt: Date? = nil) {
        self.id = id; self.name = name; self.keyword = keyword; self.target = target; self.removedAt = removedAt
        self.changedAt = changedAt
    }

    public enum Kind: Equatable { case web, appPage, folderOrFile }
    public var kind: Kind {
        if target.hasPrefix("/") || target.hasPrefix("~") { return .folderOrFile }
        let lower = target.lowercased()
        return lower.hasPrefix("http://") || lower.hasPrefix("https://") ? .web : .appPage
    }

    enum CodingKeys: String, CodingKey { case id, name, keyword, target, say, symbol, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.get(.name, "")
        keyword = try c.get(.keyword, "")
        target = try c.get(.target, "")
        say = try c.get(.say, "")
        symbol = try c.get(.symbol, "")
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }
}

/// A short name for an app: typing "st" finds it first.
public struct ShortName: Codable, Identifiable, Equatable {
    public var id: String
    public var short: String
    /// The app's place on the Mac ("/Applications/Safari.app").
    public var appPath: String
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, short: String, appPath: String, removedAt: Date? = nil, changedAt: Date? = nil) {
        self.id = id; self.short = short; self.appPath = appPath; self.removedAt = removedAt; self.changedAt = changedAt
    }

    enum CodingKeys: String, CodingKey { case id, short, appPath, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        short = try c.get(.short, "")
        appPath = try c.get(.appPath, "")
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }
}

public struct Library: Codable, Equatable {
    public static let currentFormat = 10   // 10 = several step warnings + step comments (0.48), 9 = own icons for links and keys (0.46), 8 = ready-made steps (0.44), 4 = desk setups (0.29), 5 = timer plans (0.38), 6 = step warnings (0.39), 7 = plan icon + music (0.42)
    public var format: Int
    public var groups: [SnippetGroup]
    public var snippets: [Snippet]
    public var links: [Link]
    public var shortNames: [ShortName]
    /// Bundle ids of the apps where snippets never expand while typing.
    public var offApps: [String]
    /// Web searches ("g cats"). A file from 0.1 has none: it gets the five ready-made ones.
    public var searches: [WebSearch]
    /// When the list of apps last changed (for merging).
    public var offAppsChangedAt: Date?
    /// Keys of their own for apps, links, folders, web addresses and Apple Shortcuts (0.4).
    public var keys: [OwnKey]
    /// Desk setups (0.29): iPad screen, its side, brightness, apps.
    public var desks: [DeskSetup] = []
    /// Timer plans (0.38): steps one after another in the rocket timer.
    public var plans: [TimerPlan] = []
    /// 0.44: the ready-made steps the plan editor offers. A file without them gets his five.
    public var stepChoices: [StepChoice] = StepChoice.starters

    public init(format: Int = Library.currentFormat, groups: [SnippetGroup] = [], snippets: [Snippet] = [],
                links: [Link] = [], shortNames: [ShortName] = [], offApps: [String] = [],
                searches: [WebSearch] = WebSearch.starters, offAppsChangedAt: Date? = nil,
                keys: [OwnKey] = []) {
        self.format = format; self.groups = groups; self.snippets = snippets; self.links = links
        self.shortNames = shortNames; self.offApps = offApps; self.searches = searches
        self.offAppsChangedAt = offAppsChangedAt; self.keys = keys
    }

    enum CodingKeys: String, CodingKey { case format, groups, snippets, links, shortNames, offApps, searches, offAppsChangedAt, keys, desks, plans, stepChoices }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = try c.get(.format, 1)
        groups = try c.get(.groups, [])
        snippets = try c.get(.snippets, [])
        links = try c.get(.links, [])
        shortNames = try c.get(.shortNames, [])
        offApps = try c.get(.offApps, [])
        searches = try c.get(.searches, WebSearch.starters)
        offAppsChangedAt = try c.decodeIfPresent(Date.self, forKey: .offAppsChangedAt)
        keys = try c.get(.keys, [])
        desks = try c.get(.desks, [])
        plans = try c.get(.plans, [])
        stepChoices = try c.get(.stepChoices, StepChoice.starters)
    }

    /// A first start: one empty group, so there is a place for the first snippet.
    public static func starter() -> Library {
        Library(groups: [SnippetGroup(id: "my-snippets", name: "My snippets", colour: "magenta")])
    }

    // What is in sight (not removed).
    public var activeGroups: [SnippetGroup] { groups.filter { $0.removedAt == nil } }
    public var activeLinks: [Link] { links.filter { $0.removedAt == nil } }
    public var activeShortNames: [ShortName] { shortNames.filter { $0.removedAt == nil } }
    public var activeSearches: [WebSearch] { searches.filter { $0.removedAt == nil } }
    public var activeKeys: [OwnKey] { keys.filter { $0.removedAt == nil } }
    public var activeDesks: [DeskSetup] { desks.filter { $0.removedAt == nil } }
    public var activePlans: [TimerPlan] { plans.filter { $0.removedAt == nil } }
    public var activeStepChoices: [StepChoice] { stepChoices.filter { $0.removedAt == nil } }
    /// Snippets that are not removed and whose group is not removed.
    public var activeSnippets: [Snippet] {
        let live = Set(activeGroups.map(\.id))
        return snippets.filter { $0.removedAt == nil && live.contains($0.groupID) }
    }
    public func group(_ id: String) -> SnippetGroup? { groups.first { $0.id == id } }

    /// What is really typed to get a snippet: the group's prefix + keyword + suffix. nil = no keyword.
    public func typedKeyword(of snippet: Snippet) -> String? {
        guard !snippet.keyword.isEmpty else { return nil }
        let g = group(snippet.groupID)
        return (g?.prefix ?? "") + snippet.keyword + (g?.suffix ?? "")
    }

    // MARK: Reading and writing

    public static func decode(_ data: Data) throws -> Library {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = Stamp.date(text) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "not a date: \(text)"))
        }
        return try d.decode(Library.self, from: data)
    }

    public func encoded() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(Stamp.text(date))
        }
        return try e.encode(self)
    }
}

/// Dates in the file, to the thousandth of a second ("2026-12-02T07:53:10.123Z"); older whole-second dates are read too.
public enum Stamp {
    private static func formatter(fractions: Bool) -> ISO8601DateFormatter {
        let f = ISO8601DateFormatter()
        f.formatOptions = fractions ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
        return f
    }
    public static func text(_ date: Date) -> String { formatter(fractions: true).string(from: date) }
    public static func date(_ text: String) -> Date? {
        formatter(fractions: true).date(from: text) ?? formatter(fractions: false).date(from: text)
    }
}

extension KeyedDecodingContainer {
    /// A missing value gets the default; a value of the wrong kind is an error (so a damaged file is noticed,
    /// never read as "empty").
    func get<T: Decodable>(_ key: Key, _ fallback: T) throws -> T {
        try decodeIfPresent(T.self, forKey: key) ?? fallback
    }
}
