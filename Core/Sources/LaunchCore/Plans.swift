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

        public init(id: String = UUID().uuidString, name: String, minutes: Int, colour: String) {
            self.id = id; self.name = name; self.minutes = minutes; self.colour = colour
        }
        enum CodingKeys: String, CodingKey { case id, name, minutes, colour }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.get(.id, UUID().uuidString)
            name = try c.get(.name, "Step")
            minutes = try c.get(.minutes, 5)
            colour = try c.get(.colour, "orange")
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
    public static let colours = ["orange", "green", "blue", "violet", "magenta", "amber"]

    public var totalMinutes: Int { steps.reduce(0) { $0 + max(1, $1.minutes) } }

    /// The bar line: "Plan: Focus block".
    public var title: String { "Plan: \(name)" }

    /// "6 steps · 70 min — Prepare 5, Work 25, Pause 5, …"
    public var summary: String {
        guard !steps.isEmpty else { return "No steps yet — edit it in Settings › Timer plans" }
        let list = steps.map { "\($0.name) \(max(1, $0.minutes))" }.joined(separator: ", ")
        return "\(steps.count) step\(steps.count == 1 ? "" : "s") · \(totalMinutes) min — \(list)"
    }

    public var candidate: Candidate {
        Candidate(id: "plan:\(id)", kind: .command, title: title, detail: summary, keyword: "plan")
    }

    public static let newLine = Candidate(id: "plan:new", kind: .command, title: "New timer plan",
                                          detail: "Settings › Timer plans", keyword: "plan")

    /// The first plan: his focus block.
    public static func starter() -> TimerPlan {
        TimerPlan(name: "Focus block", steps: [
            Step(name: "Prepare", minutes: 5, colour: "blue"),
            Step(name: "Work", minutes: 25, colour: "orange"),
            Step(name: "Pause", minutes: 5, colour: "green"),
            Step(name: "Work", minutes: 25, colour: "orange"),
            Step(name: "Pause", minutes: 5, colour: "green"),
            Step(name: "Clean up", minutes: 5, colour: "blue"),
        ])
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
