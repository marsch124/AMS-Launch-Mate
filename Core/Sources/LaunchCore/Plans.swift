import Foundation

// 0.38: timer plans — steps one after another (Prepare 5, Work 25, Pause 5 …) in the rocket timer.
// Plans are shared through iCloud like desk setups; the running plan is kept on this Mac only.

public struct TimerPlan: Codable, Identifiable, Equatable, SyncRecord {
    public struct Step: Codable, Identifiable, Equatable {
        public var id: String
        public var name: String
        public var minutes: Int
        /// A colour name from `TimerPlan.colours` — the digits in the menu bar take it during this step.
        public var colour: String
        /// 0.39: a soft sound and "One minute left" one minute before this step ends.
        public var warns: [Int]
        /// 0.48: kept for the one-minute warning of 0.39 (an older Launch Mate reads and writes this one).
        public var warn: Bool {
            get { warns.contains(1) }
            set { warns = newValue ? Array(Set(warns + [1])).sorted(by: >) : warns.filter { $0 != 1 } }
        }
        /// 0.48: an optional comment, shown on the splash screens of this step.
        public var note: String
        /// 0.42: the step's own icon from `TimerPlan.symbols`; "" = picked by its name (`icon`).
        public var symbol: String

        public init(id: String = UUID().uuidString, name: String, minutes: Int, colour: String, warn: Bool = false, symbol: String = "", warns: [Int]? = nil, note: String = "") {
            self.id = id; self.name = name; self.minutes = minutes; self.colour = colour; self.symbol = symbol
            self.warns = warns ?? (warn ? [1] : []); self.note = note
        }
        enum CodingKeys: String, CodingKey { case id, name, minutes, colour, warn, symbol, warns, note }
        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(id, forKey: .id); try c.encode(name, forKey: .name); try c.encode(minutes, forKey: .minutes)
            try c.encode(colour, forKey: .colour); try c.encode(warn, forKey: .warn); try c.encode(symbol, forKey: .symbol)
            try c.encode(warns, forKey: .warns); try c.encode(note, forKey: .note)
        }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.get(.id, UUID().uuidString)
            name = try c.get(.name, "Step")
            minutes = try c.get(.minutes, 5)
            colour = try c.get(.colour, "orange")
            let old = try c.get(.warn, false)
            warns = Step.cleanWarns(try c.get(.warns, old ? [1] : []))
            note = try c.get(.note, "")
            symbol = try c.get(.symbol, "")
        }
        /// Minutes before the end that can warn.
        public static let warnChoices = [1, 2, 3, 5, 10, 15]
        static func cleanWarns(_ w: [Int]) -> [Int] { Array(Set(w.filter { warnChoices.contains($0) })).sorted(by: >) }
        /// 0.42: the icon shown for this step — its own, else one from its name.
        public var icon: String { TimerPlan.isSymbolName(symbol) ? symbol : TimerPlan.stepSymbol(forName: name) }
        public var seconds: Int { max(1, minutes) * 60 }
    }

    public var id: String
    public var name: String
    public var steps: [Step]
    /// Says each new step out loud ("Work, 25 minutes").
    public var speak: Bool
    /// 0.42: the plan's own icon (an SF Symbol from `TimerPlan.symbols`); "" = the plain list sign.
    public var symbol: String
    /// 0.42: what plays while it runs: a Spotify address (spotify:playlist:<id>), a background sound ("sound:waves"), or "" = nothing.
    public var music: String
    /// 0.42: loudness of a background sound, 5…100 (Spotify keeps its own volume).
    public var volume: Int
    /// 0.43: the sound (or Spotify) is quiet during break steps (Pause, Break, Rest) and comes back after. On by default.
    public var quietInBreaks: Bool
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, name: String, steps: [Step] = [], speak: Bool = true,
                symbol: String = "", music: String = "", volume: Int = 40, quietInBreaks: Bool = true) {
        self.id = id; self.name = name; self.steps = steps; self.speak = speak; self.symbol = symbol; self.music = music
        self.volume = volume; self.quietInBreaks = quietInBreaks
    }

    enum CodingKeys: String, CodingKey { case id, name, steps, speak, symbol, music, volume, quietInBreaks = "quiet", removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, UUID().uuidString)
        name = try c.get(.name, "Plan")
        steps = try c.get(.steps, [])
        speak = try c.get(.speak, true)
        symbol = try c.get(.symbol, "")
        music = try c.get(.music, "")
        volume = try c.get(.volume, 40)
        quietInBreaks = try c.get(.quietInBreaks, true)
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }

    /// 0.42: the icon shown for this plan (page, editor, bar line).
    public var icon: String { TimerPlan.isSymbolName(symbol) ? symbol : TimerPlan.plainSymbol }
    /// 0.45: any of Apple's SF Symbols may be picked (search in the editor); this only checks it looks like a symbol name
    /// ("figure.walk"). The app draws nothing for a name this Mac does not know.
    public static func isSymbolName(_ s: String) -> Bool {
        !s.isEmpty && s.count <= 160 && s.allSatisfy { ($0.isASCII && ($0.isLowercase || $0.isNumber)) || $0 == "." }
            && !s.hasPrefix(".") && !s.hasSuffix(".")
    }
    /// 0.49.1: the Focus timer's own mark, a target (was "list.number", which read as a list, not a timer).
    public static let plainSymbol = "target"
    /// 0.42: the icons a plan can have, in the order the editor shows them (the first = no icon of its own).
    public static let symbols = [
        "target", "brain.head.profile", "laptopcomputer", "doc.text", "pencil", "book",
        "envelope", "phone", "person.2", "briefcase", "chart.bar", "eurosign.circle",
        "lightbulb", "paintbrush", "music.note", "camera", "figure.run", "dumbbell",
        "leaf", "cup.and.saucer", "fork.knife", "house", "cart", "moon.zzz",
        "checklist", "archivebox", "timer", "figure.walk", "bed.double", "bubble.left",
    ]

    /// 0.43: a break step by its name: a word Pause…, Break… or Rest.
    /// Any word counts: "Short break", "Long pause".
    public static func isBreak(_ name: String) -> Bool {
        Match.plain(name).split(whereSeparator: { !$0.isLetter }).contains { w in
            w.hasPrefix("pause") || w.hasPrefix("break") || w == "rest" || w.hasPrefix("rest ")
        }
    }

    /// 0.42: a step's icon from its name (as its colour): Work laptop, Pause cup, Prepare checklist, Clean up box; else a timer.
    public static func stepSymbol(forName name: String) -> String {
        let n = Match.plain(name).trimmingCharacters(in: .whitespaces)
        if n.hasPrefix("work") || n.hasPrefix("focus") { return "laptopcomputer" }
        if n.hasPrefix("pause") || n.hasPrefix("break") || n.hasPrefix("rest") { return "cup.and.saucer" }
        if n.hasPrefix("prep") { return "checklist" }
        if n.hasPrefix("clean") || n.hasPrefix("tidy") { return "archivebox" }
        if n.hasPrefix("move") || n.hasPrefix("stretch") || n.hasPrefix("walk") { return "figure.walk" }
        return "timer"
    }

    /// 0.42: a Spotify link as Spotify's own address, or nil when it is not one.
    /// Takes https://open.spotify.com/playlist/<id>?si=… (also /intl-de/…, album, track, artist, show, episode)
    /// and spotify:playlist:<id>. "" (no music) gives "".
    public static func spotifyURI(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return "" }
        let kinds = ["playlist", "album", "track", "artist", "show", "episode"]
        var parts: [String]
        if t.lowercased().hasPrefix("spotify:") {
            parts = t.split(separator: ":").map(String.init).dropFirst().map { $0 }
        } else if let u = URL(string: t), let host = u.host?.lowercased(), (host == "spotify.com" || host.hasSuffix(".spotify.com")) {
            parts = u.pathComponents.filter { $0 != "/" && !$0.lowercased().hasPrefix("intl-") }
        } else { return nil }
        guard parts.count >= 2, kinds.contains(parts[0].lowercased()) else { return nil }
        let id = parts[1]
        guard !id.isEmpty, id.allSatisfy({ $0.isLetter || $0.isNumber }), id.allSatisfy(\.isASCII) else { return nil }
        return "spotify:\(parts[0].lowercased()):\(id)"
    }

    /// 0.42: the background sounds the app makes itself, in the order the editor shows them.
    public static let sounds: [(id: String, word: String, symbol: String)] = [
        ("waves", "Waves", "water.waves"), ("rain", "Rain", "cloud.rain"),
        ("white", "White noise", "waveform"), ("pink", "Pink noise", "waveform.path"), ("brown", "Brown noise", "waveform.low"),
    ]
    /// 0.42: what a plan may keep in `music`: "" , a known "sound:<id>", or a Spotify link made into Spotify's address; nil = not valid.
    public static func musicValue(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("sound:") { return sounds.contains { "sound:\($0.id)" == t } ? t : nil }
        return spotifyURI(t)
    }
    /// 0.42: the background sound's id ("waves"), or nil when the plan plays Spotify or nothing.
    public var soundID: String? {
        guard music.hasPrefix("sound:") else { return nil }
        let id = String(music.dropFirst(6))
        return TimerPlan.sounds.contains { $0.id == id } ? id : nil
    }
    public var isSpotify: Bool { music.hasPrefix("spotify:") }

    /// 0.42: "Spotify" / "Waves" … for the page ("" when nothing plays).
    public var musicWord: String {
        if let s = soundID { return TimerPlan.sounds.first { $0.id == s }?.word ?? "" }
        return isSpotify ? "Spotify" : ""
    }

    /// The colours a step can have, in the order the picker shows them.
    public static let colours = ["green", "blue", "magenta", "amber", "orange", "violet"]

    /// 0.40.1: the words shown for a colour (the file keeps the old names): magenta = Pink, amber = Gold.
    public static func colourWord(_ name: String) -> String {
        switch name { case "magenta": return "Pink"; case "amber": return "Gold"; default: return name.capitalized }
    }

    /// 0.40.1 (his colours), 0.44 (his new ones): a step's colour from its name.
    /// A ready-made step with exactly that name gives its colour; else Work green, Pause blue, Movement pink,
    /// Prepare orange, Clean up orange. nil = no rule for that name (the colour stays as it is).
    public static func colour(forName name: String, choices: [StepChoice] = StepChoice.starters) -> String? {
        let n = Match.plain(name).trimmingCharacters(in: .whitespaces)
        if let c = choices.first(where: { $0.removedAt == nil && Match.plain($0.name).trimmingCharacters(in: .whitespaces) == n && !n.isEmpty }) {
            return c.colour
        }
        if n.hasPrefix("work") || n.hasPrefix("focus") { return "green" }
        if n.hasPrefix("pause") || n.hasPrefix("break") || n.hasPrefix("rest") { return "blue" }
        if n.hasPrefix("move") || n.hasPrefix("stretch") || n.hasPrefix("walk") { return "magenta" }
        if n.hasPrefix("prep") { return "orange" }
        if n.hasPrefix("clean") || n.hasPrefix("tidy") { return "orange" }
        return nil
    }

    /// The colours of the 0.38 starter, to recognise a Focus block nobody recoloured.
    public static let oldStarterColours = ["blue", "orange", "green", "orange", "green", "blue"]

    public var totalMinutes: Int { steps.reduce(0) { $0 + max(1, $1.minutes) } }

    /// The bar line: "Focus: Focus block" (0.41; was "Plan: …").
    public var title: String { "Focus: \(name)" }

    /// "6 steps · 70 min — Prepare 5, Work 25, Pause 5, …"
    public var summary: String {
        guard !steps.isEmpty else { return "No steps yet — edit it in Settings › Focus timer" }
        let list = steps.map { "\($0.name) \(max(1, $0.minutes))" }.joined(separator: ", ")
        return "\(steps.count) step\(steps.count == 1 ? "" : "s") · \(totalMinutes) min — \(list)"
    }

    public var candidate: Candidate {
        Candidate(id: "plan:\(id)", kind: .command, title: title, detail: summary, keyword: "plan")
    }

    public static let newLine = Candidate(id: "plan:new", kind: .command, title: "New focus plan",
                                          detail: "Settings › Focus timer", keyword: "plan")

    /// 0.41: the page is "Focus timer" now. The Hyper B key's old app-given names move to it; any other name is his and stays (nil).
    public static func renamedKeyName(_ name: String) -> String? {
        ["Timer plans", "Start Focus block"].contains(name) ? "Focus timer" : nil
    }

    /// The first plan: his focus block.
    public static func starter() -> TimerPlan {
        TimerPlan(name: "Focus block", steps: [
            Step(name: "Prepare", minutes: 5, colour: "magenta"),
            Step(name: "Work", minutes: 25, colour: "green"),
            Step(name: "Pause", minutes: 5, colour: "blue", warn: true),
            Step(name: "Work", minutes: 25, colour: "green"),
            Step(name: "Pause", minutes: 5, colour: "blue", warn: true),
            Step(name: "Clean up", minutes: 5, colour: "amber"),
        ])
    }

    /// 0.39.1: a copy to change: new ids, name "<name> copy" (then "copy 2", "copy 3" … if taken), no stamps.
    public func duplicate(among names: [String]) -> TimerPlan {
        // "Focus block copy" duplicated again gives "Focus block copy 2", not "… copy copy".
        let base = self.name.replacingOccurrences(of: #" copy( \d+)?$"#, with: "", options: .regularExpression)
        var name = "\(base) copy", n = 2
        let taken = Set(names.map { Match.plain($0) })
        while taken.contains(Match.plain(name)) { name = "\(base) copy \(n)"; n += 1 }
        var p = TimerPlan(name: name, steps: steps.map { var s = $0; s.id = UUID().uuidString; return s }, speak: speak,
                          symbol: symbol, music: music, volume: volume, quietInBreaks: quietInBreaks)
        p.removedAt = nil; p.changedAt = nil
        return p
    }

    /// 0.40 "Save as new": a new plan with new ids; keeps its name when no other plan has it, else "… copy" (as Duplicate).
    public func asNew(among names: [String]) -> TimerPlan {
        guard names.contains(where: { Match.plain($0) == Match.plain(name) }) else {
            var p = duplicate(among: []); p.name = name; return p
        }
        return duplicate(among: names)
    }

    /// Drag and drop: the step at `from` takes the place of the step at `to`; the others close up.
    public static func move(_ steps: [Step], from: Int, to: Int) -> [Step] {
        guard steps.indices.contains(from), steps.indices.contains(to), from != to else { return steps }
        var s = steps
        let item = s.remove(at: from)
        s.insert(item, at: to)
        return s
    }

    /// 0.49: minutes from the plan's start until each step begins: [0, 5, 30, …].
    public static func starts(_ steps: [Step]) -> [Int] {
        var sum = 0
        return steps.map { s in defer { sum += max(1, s.minutes) }; return sum }
    }

    /// 0.49: a step's start mark in the editor: "at the start", "after 35 min", from 3 hours on "after 3 h 05".
    public static func startWords(_ minutes: Int) -> String {
        if minutes <= 0 { return "at the start" }
        if minutes < 180 { return "after \(minutes) min" }
        return "after \(minutes / 60) h \(String(format: "%02d", minutes % 60))"
    }

    /// 0.49: the plan as one bar — each step's width in points, in proportion to its minutes, but never under `least`
    /// (a 1-minute step beside a 60-minute one stays visible). The widths and the gaps together fill `width`.
    public static func barParts(_ steps: [Step], width: Double, gap: Double = 2, least: Double = 6) -> [Double] {
        let n = steps.count
        guard n > 0 else { return [] }
        let room = max(0, width - gap * Double(n - 1))
        guard room > least * Double(n) else { return Array(repeating: room / Double(n), count: n) }
        let mins = steps.map { Double(max(1, $0.minutes)) }
        var fixed = Set<Int>()
        while true {
            let free = room - least * Double(fixed.count)
            let total = mins.indices.filter { !fixed.contains($0) }.reduce(0.0) { $0 + mins[$1] }
            let small = mins.indices.filter { !fixed.contains($0) && mins[$0] / total * free < least }
            if small.isEmpty { return mins.indices.map { fixed.contains($0) ? least : mins[$0] / total * free } }
            fixed.formUnion(small)
        }
    }

    /// 0.49: a copy of the step at `index`, right below it (a new id, everything else the same).
    public static func copied(_ steps: [Step], at index: Int) -> [Step] {
        guard steps.indices.contains(index) else { return steps }
        var s = steps
        var c = s[index]; c.id = UUID().uuidString
        s.insert(c, at: index + 1)
        return s
    }

    /// 0.49: Undo after the bin — the step goes back where it was (at the end when the list got shorter meanwhile).
    public static func putBack(_ step: Step, at index: Int, in steps: [Step]) -> [Step] {
        guard !steps.contains(where: { $0.id == step.id }) else { return steps }
        var s = steps
        s.insert(step, at: min(max(0, index), s.count))
        return s
    }

    /// What the editor saves: names trimmed (empty → "Step"), minutes 1…600, unknown colours → orange.
    public func cleaned() -> TimerPlan {
        var p = self
        p.name = p.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if p.name.isEmpty { p.name = "Plan" }
        if !TimerPlan.isSymbolName(p.symbol) || p.symbol == TimerPlan.plainSymbol { p.symbol = "" }
        p.music = TimerPlan.musicValue(p.music) ?? ""
        p.volume = min(100, max(5, p.volume))
        p.steps = p.steps.map { s in
            var s = s
            s.note = s.note.trimmingCharacters(in: .whitespacesAndNewlines)
            s.name = s.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.name.isEmpty { s.name = "Step" }
            s.minutes = min(600, max(1, s.minutes))
            if !TimerPlan.colours.contains(s.colour) { s.colour = "orange" }
            if !TimerPlan.isSymbolName(s.symbol) { s.symbol = "" }
            return s
        }
        return p
    }
}

/// 0.44: a ready-made step to pick in the plan editor (Prepare 5, Work 25 …). His own list, shared through iCloud.
public struct StepChoice: Codable, Identifiable, Equatable, SyncRecord {
    public var id: String
    public var name: String
    public var minutes: Int
    public var colour: String
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, name: String, minutes: Int, colour: String) {
        self.id = id; self.name = name; self.minutes = minutes; self.colour = colour
    }
    enum CodingKeys: String, CodingKey { case id, name, minutes, colour, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, UUID().uuidString)
        name = try c.get(.name, "Step")
        minutes = try c.get(.minutes, 5)
        colour = try c.get(.colour, "orange")
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }

    /// His five (17 Dec 2026). Same ids on every Mac, stamped 1970, so a change on one Mac always wins.
    public static let starters: [StepChoice] = [
        ("step-prepare", "Prepare", 5, "orange"), ("step-work", "Work", 25, "green"), ("step-pause", "Pause", 3, "blue"),
        ("step-movement", "Movement", 2, "magenta"), ("step-clean-up", "Clean up", 5, "orange"),
    ].map { var c = StepChoice(id: $0.0, name: $0.1, minutes: $0.2, colour: $0.3); c.changedAt = Date(timeIntervalSince1970: 0); return c }

    /// The step it puts into a plan: a new id; a break (Pause, Break, Rest) gets the one-minute warning.
    public func step() -> TimerPlan.Step {
        TimerPlan.Step(name: name, minutes: min(600, max(1, minutes)), colour: TimerPlan.colours.contains(colour) ? colour : "orange",
                       warn: TimerPlan.isBreak(name) && minutes > 1)
    }

    /// What the list editor saves: name trimmed (empty → "Step"), minutes 1…600, unknown colour → orange.
    public func cleaned() -> StepChoice {
        var c = self
        c.name = c.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if c.name.isEmpty { c.name = "Step" }
        c.minutes = min(600, max(1, c.minutes))
        if !TimerPlan.colours.contains(c.colour) { c.colour = "orange" }
        return c
    }
}

/// A plan that runs: which step, and when that step ends. Kept in this Mac's settings, so it survives a quit.
public struct PlanRun: Codable, Equatable {
    public var planID: String
    public var name: String
    /// The steps as they were when it started (editing the plan later does not change a running one).
    public var steps: [TimerPlan.Step]
    public var speak: Bool
    public var index: Int
    public var stepEnd: Date
    /// 0.39: the step whose one-minute warning was given (so it comes once).
    public var warnedIndex: Int?
    /// 0.48: which warnings (minutes before the end) of that step were given.
    public var warnedMarks: [Int]?
    /// 0.43: the plan's "quiet in breaks" when it started (nil in a run saved by 0.42 = on, like every plan).
    public var quietInBreaks: Bool?
    /// 0.50: paused — the seconds that were left of the step when Pause was pressed; nil = it runs.
    /// While paused `stepEnd` is not used; Go on sets it anew.
    public var pausedLeft: Int?
    public var isPaused: Bool { pausedLeft != nil }

    /// 0.50: the longest a step can get by "5 more minutes" (the same limit as in the plan window).
    public static let longestStep = 600

    /// 0.50: Pause. The clock stops; what is left of the step is kept (at least a second).
    public func paused(now: Date) -> PlanRun {
        guard pausedLeft == nil, !steps.isEmpty else { return self }
        var r = self
        r.pausedLeft = max(1, stepLeft(now: now))
        return r
    }

    /// 0.50: Go on. The step runs again with what was left of it.
    public func resumed(now: Date) -> PlanRun {
        guard let left = pausedLeft else { return self }
        var r = self
        r.stepEnd = now.addingTimeInterval(TimeInterval(left))
        r.pausedLeft = nil
        return r
    }

    /// 0.50: the seconds left of the step that runs (kept still while paused); never more than the step is long.
    public func stepLeft(now: Date) -> Int {
        guard !steps.isEmpty else { return 0 }
        if let pausedLeft { return pausedLeft }
        return min(step.seconds, max(0, Int(stepEnd.timeIntervalSince(now).rounded(.up))))
    }

    /// 0.50: "5 more minutes": the step that runs gets longer (in this run only, the saved plan is untouched),
    /// up to `longestStep` minutes. Its warnings come again before the new end — but a warning whose time is
    /// still ahead of what is left now ("10 minutes left" with 5:30 left) counts as given. nil = at the limit already.
    public func extended(by minutes: Int, now: Date) -> PlanRun? {
        guard !steps.isEmpty, minutes > 0 else { return nil }
        let i = min(index, steps.count - 1)
        let add = min(minutes, PlanRun.longestStep - max(1, steps[i].minutes))
        guard add > 0 else { return nil }
        var r = self
        r.steps[i].minutes = max(1, steps[i].minutes) + add
        if let p = pausedLeft { r.pausedLeft = p + add * 60 } else { r.stepEnd = stepEnd.addingTimeInterval(TimeInterval(add * 60)) }
        let left = stepLeft(now: now) + add * 60
        r.warnedIndex = i
        r.warnedMarks = r.steps[i].warns.filter { $0 * 60 >= left }.sorted()
        return r
    }

    /// 0.50: when each step starts by the clock: nil for the steps done and the one that runs, and for every
    /// step while the plan is paused (nobody knows when it goes on).
    public func startTimes(now: Date) -> [Date?] {
        guard pausedLeft == nil, !steps.isEmpty else { return steps.map { _ in nil } }
        var at = max(stepEnd, now)
        return steps.enumerated().map { i, s in
            guard i > index else { return nil }
            defer { at = at.addingTimeInterval(TimeInterval(s.seconds)) }
            return at
        }
    }

    /// 0.50: when the whole plan ends by the clock; nil while it is paused.
    public func endTime(now: Date) -> Date? {
        pausedLeft == nil && !steps.isEmpty ? now.addingTimeInterval(TimeInterval(secondsLeft(now: now))) : nil
    }

    /// 0.50: how far the whole plan is, 0…1 (for the mark on the plan's bar).
    public func share(now: Date) -> Double {
        min(1, max(0, 1 - Double(secondsLeft(now: now)) / Double(max(1, totalSeconds))))
    }

    /// 0.43: the sound should be quiet now (a break step of a plan that wants it).
    public var quietNow: Bool { (quietInBreaks ?? true) && TimerPlan.isBreak(step.name) }

    public init(plan: TimerPlan, now: Date) {
        planID = plan.id; name = plan.name; steps = plan.steps; speak = plan.speak
        quietInBreaks = plan.quietInBreaks
        index = 0
        stepEnd = now.addingTimeInterval(TimeInterval(plan.steps.first?.seconds ?? 60))
    }

    public var step: TimerPlan.Step { steps[min(index, steps.count - 1)] }
    public var totalSeconds: Int { steps.reduce(0) { $0 + $1.seconds } }
    /// 0.49.2: what is left of the whole plan at `now`: the rest of the step that runs and every step after it.
    public func secondsLeft(now: Date) -> Int {
        guard !steps.isEmpty else { return 0 }
        // Never more than the step is long: a clock a few seconds behind a Skip must not add a minute.
        let rest = stepLeft(now: now)
        return min(totalSeconds, rest + steps.dropFirst(min(index, steps.count - 1) + 1).reduce(0) { $0 + $1.seconds })
    }
    /// 0.49.2: "40 min left" (a started minute counts whole, never below 1); from 3 hours on "3 h 05 left".
    public static func minutesLeftWords(_ seconds: Int) -> String {
        let m = max(1, (seconds + 59) / 60)
        return m < 180 ? "\(m) min left" : "\(m / 60) h \(m % 60 < 10 ? "0" : "")\(m % 60) left"
    }

    /// "Work · step 2 of 6"
    public var stepLine: String { "\(step.name) · step \(index + 1) of \(steps.count)" }

    /// What happens by `now`: the steps that began meanwhile (newest last) and whether the whole plan is over.
    /// Uses the wall clock, so a Mac that slept or an app that was closed catches up.
    public func advanced(to now: Date) -> (run: PlanRun, began: [Int], finished: Bool) {
        var r = self, began: [Int] = []
        guard pausedLeft == nil else { return (self, [], false) }   // 0.50: a paused plan stands still
        while r.stepEnd <= now {
            if r.index + 1 >= r.steps.count { return (r, began, true) }
            r.index += 1
            r.stepEnd = r.stepEnd.addingTimeInterval(TimeInterval(r.steps[r.index].seconds))
            began.append(r.index)
        }
        return (r, began, false)
    }

    /// Skip: the next step starts now with its full length. nil = that was the last step (the plan ends).
    public func skipped(now: Date) -> PlanRun? {
        guard index + 1 < steps.count else { return nil }
        var r = self
        r.index += 1
        r.stepEnd = now.addingTimeInterval(TimeInterval(steps[r.index].seconds))
        r.pausedLeft = nil   // 0.50: Skip on a paused plan: the next step runs
        return r
    }

    /// 0.39: true when the step that runs wants a warning, has a minute or less left, is longer than a minute,
    /// and was not warned yet.
    public func warningDue(now: Date) -> Bool { warningMark(now: now) != nil }

    /// 0.48: the warning (minutes before the end) that is due now, the closest one; nil = none.
    public func warningMark(now: Date) -> Int? {
        let left = stepEnd.timeIntervalSince(now)
        guard left > 0, pausedLeft == nil else { return nil }   // 0.50: no warnings while paused
        let done = warnedIndex == index ? (warnedMarks ?? [1]) : []
        return step.warns.filter { $0 * 60 < step.seconds && left <= Double($0 * 60) && !done.contains($0) }.min()
    }

    /// 0.48: gives the due warning: marks it and every farther one as given; returns its minutes.
    public mutating func giveWarning(now: Date) -> Int? {
        guard let m = warningMark(now: now) else { return nil }
        let left = stepEnd.timeIntervalSince(now)
        let done = warnedIndex == index ? (warnedMarks ?? [1]) : []
        warnedMarks = Array(Set(done).union(step.warns.filter { left <= Double($0 * 60) })).sorted()
        warnedIndex = index
        return m
    }

    /// The words said when a step begins: "Work, 25 minutes".
    public static func spoken(_ step: TimerPlan.Step) -> String {
        "\(step.name), \(TimerAsk.words(step.seconds))"
    }
}

/// 0.38: words that show the running plan's lines in the bar: "plan", "skip", "stop" (3 letters or more).
public enum PlanAsk {
    public static func asked(_ typed: String) -> Bool {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        return q.count >= 3 && ["plan", "skip", "stop"].contains { $0.hasPrefix(q) }
    }
}

/// 0.39: finished plans, to count them per week. Kept on this Mac (plan-log.json).
public struct PlanDone: Codable, Equatable {
    public var planID: String
    public var name: String
    public var at: Date
    public init(planID: String, name: String, at: Date) { self.planID = planID; self.name = name; self.at = at }
}

public enum PlanLog {
    /// How many times the plan was finished this week (weeks start on Monday, as in Sweden).
    public static func thisWeek(_ log: [PlanDone], planID: String, now: Date, timeZone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = timeZone
        guard let week = cal.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return log.filter { $0.planID == planID && week.contains($0.at) }.count
    }

    /// "3 this week", "once this week", "" for none.
    public static func words(_ n: Int) -> String { n == 0 ? "" : n == 1 ? "once this week" : "\(n) times this week" }

    /// Keeps the log small: entries older than 60 days go.
    public static func trimmed(_ log: [PlanDone], now: Date) -> [PlanDone] {
        log.filter { now.timeIntervalSince($0.at) < 60 * 86_400 }
    }

    /// 0.39: the Hyper key the first plan gets once: Hyper B ("block"), unless B is taken.
    public static let focusKeyCode = 11, hyper = 6912
    /// 0.40: Hyper B opens the plan list in Settings (it started Focus block in 0.39).
    public static let chooserLink = "amslaunch://page/plans", oldFocusLink = "amslaunch://plan/focus-block"
}
