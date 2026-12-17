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
        public var warn: Bool

        public init(id: String = UUID().uuidString, name: String, minutes: Int, colour: String, warn: Bool = false) {
            self.id = id; self.name = name; self.minutes = minutes; self.colour = colour; self.warn = warn
        }
        enum CodingKeys: String, CodingKey { case id, name, minutes, colour, warn }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.get(.id, UUID().uuidString)
            name = try c.get(.name, "Step")
            minutes = try c.get(.minutes, 5)
            colour = try c.get(.colour, "orange")
            warn = try c.get(.warn, false)
        }
        public var seconds: Int { max(1, minutes) * 60 }
    }

    public var id: String
    public var name: String
    public var steps: [Step]
    /// Says each new step out loud ("Work, 25 minutes").
    public var speak: Bool
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, name: String, steps: [Step] = [], speak: Bool = true) {
        self.id = id; self.name = name; self.steps = steps; self.speak = speak
    }

    enum CodingKeys: String, CodingKey { case id, name, steps, speak, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, UUID().uuidString)
        name = try c.get(.name, "Plan")
        steps = try c.get(.steps, [])
        speak = try c.get(.speak, true)
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }

    /// The colours a step can have, in the order the picker shows them.
    public static let colours = ["green", "blue", "magenta", "amber", "orange", "violet"]

    /// 0.40.1: the words shown for a colour (the file keeps the old names): magenta = Pink, amber = Gold.
    public static func colourWord(_ name: String) -> String {
        switch name { case "magenta": return "Pink"; case "amber": return "Gold"; default: return name.capitalized }
    }

    /// 0.40.1 (his colours): a step's colour from its name — Work green, Pause blue, Prepare pink, Clean up gold.
    /// nil = no rule for that name (the colour stays as it is).
    public static func colour(forName name: String) -> String? {
        let n = Match.plain(name).trimmingCharacters(in: .whitespaces)
        if n.hasPrefix("work") || n.hasPrefix("focus") { return "green" }
        if n.hasPrefix("pause") || n.hasPrefix("break") || n.hasPrefix("rest") { return "blue" }
        if n.hasPrefix("prep") { return "magenta" }
        if n.hasPrefix("clean") || n.hasPrefix("tidy") { return "amber" }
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
        var p = TimerPlan(name: name, steps: steps.map { var s = $0; s.id = UUID().uuidString; return s }, speak: speak)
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

    /// What the editor saves: names trimmed (empty → "Step"), minutes 1…600, unknown colours → orange.
    public func cleaned() -> TimerPlan {
        var p = self
        p.name = p.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if p.name.isEmpty { p.name = "Plan" }
        p.steps = p.steps.map { s in
            var s = s
            s.name = s.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.name.isEmpty { s.name = "Step" }
            s.minutes = min(600, max(1, s.minutes))
            if !TimerPlan.colours.contains(s.colour) { s.colour = "orange" }
            return s
        }
        return p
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

    public init(plan: TimerPlan, now: Date) {
        planID = plan.id; name = plan.name; steps = plan.steps; speak = plan.speak
        index = 0
        stepEnd = now.addingTimeInterval(TimeInterval(plan.steps.first?.seconds ?? 60))
    }

    public var step: TimerPlan.Step { steps[min(index, steps.count - 1)] }
    public var totalSeconds: Int { steps.reduce(0) { $0 + $1.seconds } }

    /// "Work · step 2 of 6"
    public var stepLine: String { "\(step.name) · step \(index + 1) of \(steps.count)" }

    /// What happens by `now`: the steps that began meanwhile (newest last) and whether the whole plan is over.
    /// Uses the wall clock, so a Mac that slept or an app that was closed catches up.
    public func advanced(to now: Date) -> (run: PlanRun, began: [Int], finished: Bool) {
        var r = self, began: [Int] = []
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
        return r
    }

    /// 0.39: true when the step that runs wants a warning, has a minute or less left, is longer than a minute,
    /// and was not warned yet.
    public func warningDue(now: Date) -> Bool {
        let left = stepEnd.timeIntervalSince(now)
        return step.warn && step.seconds > 60 && left > 0 && left <= 60 && warnedIndex != index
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
