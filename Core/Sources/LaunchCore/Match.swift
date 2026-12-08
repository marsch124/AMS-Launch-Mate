import Foundation

/// One line the bar can show.
public struct Candidate: Equatable, Identifiable {
    public enum Kind: String, CaseIterable, Codable { case answer, app, link, snippet, command, file }

    /// Also the key under which picks are counted: "app:/Applications/Safari.app", "link:<id>", "snippet:<id>", "command:sleep".
    public var id: String
    public var kind: Kind
    public var title: String
    /// The small grey words: a web address, the start of a snippet's text, what a command does.
    public var detail: String
    /// A short name that finds it at once ("st"); empty = none.
    public var keyword: String
    /// One of the user's own AMS apps: these come first.
    public var isOwn: Bool
    /// More words that find it ("dark mode" for the day and night switch); never shown.
    public var also: [String]
    /// 0 = none. Lines of one set (the AMS Hand Over Mac lines) with a rank keep that order among the places
    /// they win anyway; a line picked before is left where its picks put it.
    public var rank: Int
    /// A snippet's whole text (0.19): found by words inside it, below every match on a name or keyword; never shown.
    public var body: String

    public init(id: String, kind: Kind, title: String, detail: String = "", keyword: String = "", isOwn: Bool = false,
                also: [String] = [], rank: Int = 0, body: String = "") {
        self.id = id; self.kind = kind; self.title = title; self.detail = detail; self.keyword = keyword; self.isOwn = isOwn
        self.also = also; self.rank = rank; self.body = body
    }
}

/// How often and when something was picked in the bar.
public struct Use: Codable, Equatable {
    public var count: Int
    public var last: Date
    public init(count: Int, last: Date) { self.count = count; self.last = last }
}

public struct Uses: Codable, Equatable {
    public var byKey: [String: Use]
    /// What was picked after exactly this typed word (0.13). Key: "word" + US separator + line id.
    public var byWord: [String: Use]
    public init(byKey: [String: Use] = [:], byWord: [String: Use] = [:]) { self.byKey = byKey; self.byWord = byWord }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        byKey = try c.decode([String: Use].self, forKey: .byKey)
        byWord = try c.decodeIfPresent([String: Use].self, forKey: .byWord) ?? [:]
    }

    static let sep = "\u{1F}"

    public mutating func note(_ key: String, typed: String = "", now: Date = Date()) {
        byKey[key] = Use(count: (byKey[key]?.count ?? 0) + 1, last: now)
        let w = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        if !w.isEmpty {
            let k = w + Uses.sep + key
            byWord[k] = Use(count: (byWord[k]?.count ?? 0) + 1, last: now)
        }
    }

    /// What was picked after this typed word; if never typed, after the longest shorter start of it.
    func wordUse(_ id: String, typed q: String) -> Use? {
        var w = q
        while !w.isEmpty {
            if let u = byWord[w + Uses.sep + id] { return u }
            // Only fall back when nothing at all was picked after this exact word.
            if byWord.keys.contains(where: { $0.hasPrefix(w + Uses.sep) }) { return nil }
            w.removeLast()
        }
        return nil
    }
}

public enum Match {
    /// Lower case, accents folded ("Åre" is found by "are").
    public static func plain(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
    }

    /// Two or more colons at the start become one ("::thumb" → ":thumb"); anything else stays as typed.
    public static func oneColon(_ typed: String) -> String {
        guard typed.hasPrefix("::") else { return typed }
        let rest = typed.drop(while: { $0 == ":" })
        // Colons alone stay as typed: "::" lists the keywords that start with it, not every emoji.
        guard !rest.trimmingCharacters(in: .whitespaces).isEmpty else { return typed }
        return ":" + rest
    }

    /// How well the typed text fits a name. 0 = not at all; 100 = the same text.
    public static func score(_ typed: String, in name: String) -> Double {
        let q = plain(typed).trimmingCharacters(in: .whitespaces)
        let n = plain(name)
        guard !q.isEmpty, !n.isEmpty else { return 0 }
        if n == q { return 100 }
        // A shorter name fits a little better than a longer one.
        let tail = min(9, Double(n.count - q.count) * 0.2)
        if n.hasPrefix(q) { return 90 - tail }
        let words = n.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        if words.dropFirst().contains(where: { $0.hasPrefix(q) }) { return 75 - tail }
        // The first letters of the words: "fs" finds "Financial Steward".
        let initials = String(words.compactMap(\.first))
        if q.count >= 2, initials.hasPrefix(q) { return 70 - tail }
        if n.contains(q) { return 55 - tail }
        // All letters in order, anywhere: "sfri" finds "Safari".
        guard q.count >= 3 else { return 0 }
        var rest = Substring(n)
        var first: String.Index?
        var last = n.startIndex
        for ch in q {
            guard let at = rest.firstIndex(of: ch) else { return 0 }
            if first == nil { first = at }
            last = at
            rest = rest[rest.index(after: at)...]
        }
        let spread = n.distance(from: first ?? n.startIndex, to: last) + 1 - q.count
        return max(5, 35 - Double(spread) * 3)
    }
}

public enum Ranking {
    /// What a candidate is worth for the typed text. 0 = not shown.
    public static func worth(_ c: Candidate, typed: String, uses: Uses, now: Date) -> Double {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        var base = fit(c, typed: q)
        // "::thumb" finds what ":thumb" finds (0.17.3): colons typed twice at the start count once.
        let one = Match.oneColon(q)
        if one != q { base = max(base, fit(c, typed: one)) }
        guard base > 0 else { return 0 }
        if c.isOwn { base += 8 }
        if let use = uses.byKey[c.id] {
            base += min(40, 7 * log2(1 + Double(use.count)))        // picked often
            if now.timeIntervalSince(use.last) < 7 * 86_400 { base += 10 }   // picked this week
        }
        // Picked after exactly this typed word (or its longest shorter start): counts most, newer picks more.
        if let u = uses.wordUse(c.id, typed: q) {
            base += min(60, 12 * log2(1 + Double(u.count)))
            if now.timeIntervalSince(u.last) < 7 * 86_400 { base += 10 }
        }
        return base
    }

    /// What a match inside a snippet's text is worth: less than the weakest name match left after the snippet cut (1).
    static let textMatchScore = 0.5

    /// How well the typed text (already plain) fits the line's name, its other words and its keyword.
    static func fit(_ c: Candidate, typed q: String) -> Double {
        var base = Match.score(q, in: c.title)
        // A word of its own finds it a little lower than its name does.
        for word in c.also { base = max(base, Match.score(q, in: word) - 10) }
        // A snippet found by its name stands back a little, so apps and links come first
        // (a big pack of snippets must not crowd them out). Found by its keyword it does not.
        if c.kind == .snippet, base > 0 { base = max(1, base - 15) }
        if !c.keyword.isEmpty {
            let k = Match.plain(c.keyword)
            if k == q { base = max(base, 200) }                     // the short name itself: always first
            else if k.hasPrefix(q) { base = max(base, 85) }
        }
        // Words inside a snippet's text (0.19): at least 3 letters, one pass, and always below any name or keyword match.
        if base == 0, c.kind == .snippet, q.count >= 3, !c.body.isEmpty,
           c.body.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil { return textMatchScore }
        return base
    }

    /// The best lines for the typed text, best first. Nothing typed: what was picked most.
    public static func results(typed: String, candidates: [Candidate], uses: Uses, now: Date = Date(), limit: Int = 40) -> [Candidate] {
        let q = typed.trimmingCharacters(in: .whitespaces)
        if q.isEmpty {
            var picked: [(line: Candidate, use: Use)] = []
            for c in candidates {
                if let use = uses.byKey[c.id] { picked.append((c, use)) }
            }
            picked.sort { a, b in
                if a.use.count != b.use.count { return a.use.count > b.use.count }
                if a.use.last != b.use.last { return a.use.last > b.use.last }
                return a.line.title < b.line.title
            }
            return picked.prefix(limit).map { $0.line }
        }
        var scored: [(line: Candidate, worth: Double)] = []
        for c in candidates {
            let w = worth(c, typed: q, uses: uses, now: now)
            if w > 0 { scored.append((c, w)) }
        }
        scored.sort { a, b in
            if a.worth != b.worth { return a.worth > b.worth }
            // Same worth: a ranked set (0.18) stays together, in its rank, ahead of unranked lines.
            if (a.line.rank > 0) != (b.line.rank > 0) { return a.line.rank > 0 }
            if a.line.rank != b.line.rank { return a.line.rank < b.line.rank }
            return a.line.title.localizedCaseInsensitiveCompare(b.line.title) == .orderedAscending
        }
        // Ranked lines (0.18) swap among their own places only: nothing else moves.
        let slots = scored.indices.filter { scored[$0].line.rank > 0 && uses.byKey[scored[$0].line.id] == nil }
        let ordered = slots.map { scored[$0] }.sorted { $0.line.rank < $1.line.rank }
        for (slot, item) in zip(slots, ordered) { scored[slot] = item }
        return scored.prefix(limit).map { $0.line }
    }

    /// For the look with coloured groups: the same lines, kept in their order, gathered by kind;
    /// the kind of the best line comes first.
    public static func grouped(_ results: [Candidate]) -> [(kind: Candidate.Kind, lines: [Candidate])] {
        var order: [Candidate.Kind] = []
        var byKind: [Candidate.Kind: [Candidate]] = [:]
        for c in results {
            if byKind[c.kind] == nil { order.append(c.kind) }
            byKind[c.kind, default: []].append(c)
        }
        return order.map { ($0, byKind[$0] ?? []) }
    }
}

/// The Mac commands the bar offers.
public enum Command: String, CaseIterable {
    case sleep, lock, emptyBin, quitAll, settings, card

    public var title: String {
        switch self {
        case .sleep: return "Sleep"
        case .lock: return "Lock the Mac"
        case .emptyBin: return "Empty the Bin"
        case .quitAll: return "Quit all apps"
        case .settings: return "Launch Mate settings"
        case .card: return "Card of your keys"
        }
    }
    public var detail: String {
        switch self {
        case .sleep: return "Puts the Mac to sleep"
        case .lock: return "Shows the login window"
        case .emptyBin: return "Asks first — cannot be undone"
        case .quitAll: return "Asks first — apps with unsaved work ask too"
        case .settings: return "Snippets, links, the look of the bar"
        case .card: return "Every key of your own and what it opens"
        }
    }
    /// Apple's symbol for the line.
    public var symbol: String {
        switch self {
        case .sleep: return "moon"
        case .lock: return "lock"
        case .emptyBin: return "trash"
        case .quitAll: return "xmark.circle"
        case .settings: return "gearshape"
        case .card: return "keyboard"
        }
    }
    public var candidate: Candidate {
        Candidate(id: "command:\(rawValue)", kind: .command, title: title, detail: detail)
    }
}

/// Two clean taps on ⌘ open the bar: press, let go, press, let go — quickly, with no other key in between.
public struct DoubleTap {
    /// The longest a tap may be held, and the longest pause between the two taps (seconds).
    public var maxHold: Double
    public var maxPause: Double

    private var firstDown: Double?
    private var firstUp: Double?
    private var secondDown: Double?

    public init(maxHold: Double = 0.3, maxPause: Double = 0.35) { self.maxHold = maxHold; self.maxPause = maxPause }

    /// ⌘ went down or up (and no other modifier key is held). True = the second tap just ended: open the bar.
    public mutating func command(down: Bool, at time: Double) -> Bool {
        if down {
            if let up = firstUp, time - up <= maxPause { secondDown = time }
            else { reset(); firstDown = time }
            return false
        }
        if let d2 = secondDown {
            reset()
            return time - d2 <= maxHold
        }
        if let d1 = firstDown, firstUp == nil, time - d1 <= maxHold { firstUp = time } else { reset() }
        return false
    }

    /// Any other key, modifier or mouse click: start again.
    public mutating func reset() { firstDown = nil; firstUp = nil; secondDown = nil }
}
