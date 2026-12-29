import XCTest
@testable import LaunchCore

final class PlanTests: XCTestCase {
    /// 0.38: a plan runs step after step on the wall clock, catches up after a sleep, skips, ends, and is shared.
    func testPlanRunsStepsInOrder() throws {
        let plan = TimerPlan.starter()
        XCTAssertEqual(plan.steps.map(\.minutes), [5, 25, 5, 25, 5, 5])
        XCTAssertEqual(plan.totalMinutes, 70)
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        let run = PlanRun(plan: plan, now: t0)
        XCTAssertEqual(run.step.name, "Prepare")
        XCTAssertEqual(run.stepEnd, t0.addingTimeInterval(300))

        // 4 minutes in: still Prepare.
        var a = run.advanced(to: t0.addingTimeInterval(240))
        XCTAssertEqual(a.run.index, 0); XCTAssertTrue(a.began.isEmpty); XCTAssertFalse(a.finished)
        // 31 minutes in (Mac slept): Work began at 5, Pause at 30.
        a = run.advanced(to: t0.addingTimeInterval(31 * 60))
        XCTAssertEqual(a.began, [1, 2]); XCTAssertEqual(a.run.step.name, "Pause")
        XCTAssertEqual(a.run.stepEnd, t0.addingTimeInterval(35 * 60))
        // 70 minutes: over.
        XCTAssertTrue(run.advanced(to: t0.addingTimeInterval(70 * 60)).finished)

        // Skip from Prepare at minute 2: Work starts now, full 25 minutes.
        let skipped = try XCTUnwrap(run.skipped(now: t0.addingTimeInterval(120)))
        XCTAssertEqual(skipped.index, 1)
        XCTAssertEqual(skipped.stepEnd, t0.addingTimeInterval(120 + 25 * 60))
        var last = run; last.index = 5
        XCTAssertNil(last.skipped(now: t0))
        XCTAssertEqual(PlanRun.spoken(plan.steps[1]), "Work, 25 minutes")

        // Drag: Clean up (5) onto Prepare (0).
        XCTAssertEqual(TimerPlan.move(plan.steps, from: 5, to: 0).map(\.name), ["Clean up", "Prepare", "Work", "Pause", "Work", "Pause"])
        // Cleaning: empty name, 0 minutes, unknown colour.
        var odd = plan; odd.name = "  "; odd.steps[0].minutes = 0; odd.steps[0].name = ""; odd.steps[0].colour = "teal"
        let c = odd.cleaned()
        XCTAssertEqual(c.name, "Plan"); XCTAssertEqual(c.steps[0].minutes, 1); XCTAssertEqual(c.steps[0].name, "Step"); XCTAssertEqual(c.steps[0].colour, "orange")

        // Shared file: plans survive a write and a merge; the format says 5 so an older Launch Mate does not drop them.
        var lib = Library.starter(); lib.plans = [plan]
        let back = try Library.decode(lib.encoded())
        XCTAssertEqual(back.plans, [plan])
        XCTAssertGreaterThanOrEqual(Library.currentFormat, 5)   // 6 since 0.39
        XCTAssertEqual(Library.merged(base: Library.starter(), with: back).activePlans.map(\.name), ["Focus block"])
    }

    /// 0.48: several warnings per step, each once; old files (warn true) mean 1 min; comment survives a write.
    func testSeveralWarningsAndNote() throws {
        var step = TimerPlan.Step(name: "Work", minutes: 25, colour: "green", warns: [5, 1], note: "Phone away")
        let back = try JSONDecoder().decode(TimerPlan.Step.self, from: JSONEncoder().encode(step))
        XCTAssertEqual(back.warns, [5, 1]); XCTAssertEqual(back.note, "Phone away"); XCTAssertTrue(back.warn)
        let old = try JSONDecoder().decode(TimerPlan.Step.self, from: Data(#"{"name":"Pause","minutes":5,"colour":"blue","warn":true}"#.utf8))
        XCTAssertEqual(old.warns, [1])
        step.minutes = 25
        let plan = TimerPlan(name: "P", steps: [step])
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var run = PlanRun(plan: plan, now: t0)
        XCTAssertNil(run.warningMark(now: t0 + 600))
        XCTAssertEqual(run.giveWarning(now: t0 + 1201), 5)      // 4:59 left
        XCTAssertNil(run.warningMark(now: t0 + 1250))           // 5 min given once
        XCTAssertEqual(run.giveWarning(now: t0 + 1441), 1)      // 59 s left
        XCTAssertNil(run.warningMark(now: t0 + 1450))
    }

    /// 0.39: one-minute warning once per step; finished plans counted Monday to Sunday.
    func testWarningAndWeeklyCount() {
        let plan = TimerPlan.starter()
        XCTAssertEqual(plan.steps.map(\.warn), [false, false, true, false, true, false])
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var run = PlanRun(plan: plan, now: t0)
        run.index = 2; run.stepEnd = t0.addingTimeInterval(300)          // Pause, 5 minutes left
        XCTAssertFalse(run.warningDue(now: t0))
        XCTAssertTrue(run.warningDue(now: t0.addingTimeInterval(241)))   // 59 s left
        run.warnedIndex = 2
        XCTAssertFalse(run.warningDue(now: t0.addingTimeInterval(250)))  // only once
        run.index = 1                                                     // Work: no warning
        XCTAssertFalse(run.warningDue(now: t0.addingTimeInterval(250)))

        let utc = TimeZone(identifier: "Europe/Stockholm")!
        let f = ISO8601DateFormatter()
        func d(_ s: String) -> Date { f.date(from: s)! }
        let log = [PlanDone(planID: "a", name: "A", at: d("2026-12-13T20:00:00Z")),   // Sunday before
                   PlanDone(planID: "a", name: "A", at: d("2026-12-14T08:00:00Z")),   // Monday
                   PlanDone(planID: "a", name: "A", at: d("2026-12-17T08:00:00Z")),
                   PlanDone(planID: "b", name: "B", at: d("2026-12-17T09:00:00Z"))]
        XCTAssertEqual(PlanLog.thisWeek(log, planID: "a", now: d("2026-12-17T12:00:00Z"), timeZone: utc), 2)
        XCTAssertEqual(PlanLog.words(2), "2 times this week")
        XCTAssertEqual(PlanLog.words(1), "once this week")
        XCTAssertEqual(PlanLog.trimmed(log, now: d("2027-02-14T09:00:00Z")).count, 2)
    }

    /// 0.39.1: Duplicate makes an independent copy with a free name.
    func testDuplicate() {
        let a = TimerPlan.starter()
        let c = a.duplicate(among: ["Focus block", "Focus block copy"])
        XCTAssertEqual(c.name, "Focus block copy 2")
        XCTAssertNotEqual(c.id, a.id)
        XCTAssertTrue(Set(c.steps.map(\.id)).isDisjoint(with: a.steps.map(\.id)))
        XCTAssertEqual(c.steps.map(\.name), a.steps.map(\.name))
        XCTAssertEqual(c.steps.map(\.warn), a.steps.map(\.warn))
        XCTAssertNil(c.changedAt)
        XCTAssertEqual(a.duplicate(among: ["Focus block"]).name, "Focus block copy")
        // 0.40 Save as new: a new name stays; the same name becomes "… copy".
        var renamed = a; renamed.name = "Short focus"
        XCTAssertEqual(renamed.asNew(among: ["Focus block"]).name, "Short focus")
        XCTAssertNotEqual(renamed.asNew(among: ["Focus block"]).id, a.id)
        XCTAssertEqual(a.asNew(among: ["Focus block"]).name, "Focus block copy")
        XCTAssertEqual(c.duplicate(among: ["Focus block", "Focus block copy", "Focus block copy 2"]).name, "Focus block copy 3")
    }

    /// 0.40.1: his colours — Work green, Pause blue, Prepare pink, Clean up gold; Pink and Gold as words.
    func testColoursFollowTheName() {
        XCTAssertEqual(TimerPlan.starter().steps.map(\.colour), ["magenta", "green", "blue", "green", "blue", "amber"])
        XCTAssertEqual(TimerPlan.colour(forName: "Work"), "green")
        XCTAssertEqual(TimerPlan.colour(forName: "Pause"), "blue")
        XCTAssertEqual(TimerPlan.colour(forName: "Prepare"), "orange")   // 0.44: his new colours
        XCTAssertEqual(TimerPlan.colour(forName: "Clean up"), "orange")
        XCTAssertEqual(TimerPlan.colour(forName: "Movement"), "magenta")
        XCTAssertNil(TimerPlan.colour(forName: "Reading"))
        XCTAssertEqual(TimerPlan.colourWord("magenta"), "Pink")
        XCTAssertEqual(TimerPlan.colourWord("amber"), "Gold")
        XCTAssertEqual(TimerPlan.colourWord("green"), "Green")
    }

    /// 0.41: the words say Focus timer.
    func testFocusTimerWords() {
        let p = TimerPlan.starter()
        XCTAssertEqual(p.candidate.title, "Focus: Focus block")
        XCTAssertEqual(TimerPlan.newLine.detail, "Settings › Focus timer")
        XCTAssertEqual(TimerPlan.renamedKeyName("Timer plans"), "Focus timer")
        XCTAssertNil(TimerPlan.renamedKeyName("My B key"))
    }

    /// 0.42: a Spotify link becomes Spotify's own address; anything else is refused; an icon outside the list is dropped.
    func testMusicAndIcon() {
        XCTAssertEqual(TimerPlan.spotifyURI("https://open.spotify.com/playlist/37i9dQZF1DWT5lkChsPmpy?si=abc123"), "spotify:playlist:37i9dQZF1DWT5lkChsPmpy")
        XCTAssertEqual(TimerPlan.spotifyURI("https://open.spotify.com/intl-de/album/1ATL5GLyefJaxhQzSPVrLX"), "spotify:album:1ATL5GLyefJaxhQzSPVrLX")
        XCTAssertEqual(TimerPlan.spotifyURI(" spotify:playlist:37i9dQZF1DWT5lkChsPmpy "), "spotify:playlist:37i9dQZF1DWT5lkChsPmpy")
        XCTAssertEqual(TimerPlan.spotifyURI(""), "")
        XCTAssertNil(TimerPlan.spotifyURI("https://example.com/playlist/abc"))
        XCTAssertNil(TimerPlan.spotifyURI("my focus music"))
        XCTAssertNil(TimerPlan.spotifyURI("spotify:playlist:a\"b"))
        var p = TimerPlan(name: "Deep work", steps: [.init(name: "Work", minutes: 25, colour: "green")], symbol: "Not a symbol!",
                          music: "https://open.spotify.com/playlist/37i9dQZF1DWT5lkChsPmpy?si=x")
        p = p.cleaned()
        XCTAssertEqual(p.symbol, "")
        XCTAssertEqual(p.icon, "target")   // 0.49.1: the Focus timer's mark
        XCTAssertEqual(p.music, "spotify:playlist:37i9dQZF1DWT5lkChsPmpy")
        XCTAssertEqual(p.musicWord, "Spotify")
        XCTAssertTrue(p.isSpotify)
        // Background sounds: known ones kept, unknown refused.
        XCTAssertEqual(TimerPlan.musicValue("sound:waves"), "sound:waves")
        XCTAssertNil(TimerPlan.musicValue("sound:thunder"))
        var w = TimerPlan(name: "Calm", steps: [.init(name: "Work", minutes: 25, colour: "green")], music: "sound:rain", volume: 500).cleaned()
        XCTAssertEqual(w.soundID, "rain"); XCTAssertEqual(w.musicWord, "Rain"); XCTAssertEqual(w.volume, 100)
        w.music = "sound:thunder"; XCTAssertNil(w.soundID)
        // 0.43: quiet in breaks — on by default, only on Pause/Break/Rest steps.
        XCTAssertTrue(TimerPlan.isBreak("Pause")); XCTAssertTrue(TimerPlan.isBreak("short break")); XCTAssertFalse(TimerPlan.isBreak("Work")); XCTAssertFalse(TimerPlan.isBreak("Restart"))
        let starter = TimerPlan.starter()
        XCTAssertTrue(starter.quietInBreaks)
        var run = PlanRun(plan: starter, now: Date())
        XCTAssertFalse(run.quietNow)   // Prepare
        run.index = 2; XCTAssertTrue(run.quietNow)   // Pause
        run.quietInBreaks = nil; XCTAssertTrue(run.quietNow)   // a run saved by 0.42: on, like every plan
        run.quietInBreaks = false; XCTAssertFalse(run.quietNow)
        let old = try! JSONDecoder().decode(TimerPlan.self, from: Data(#"{"id":"x","name":"Old","steps":[]}"#.utf8))
        XCTAssertTrue(old.quietInBreaks)
        p.symbol = "brain.head.profile"
        XCTAssertEqual(p.duplicate(among: []).icon, "brain.head.profile")
        let back = try! JSONDecoder().decode(TimerPlan.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(back.music, p.music); XCTAssertEqual(back.symbol, p.symbol)
        // Step icons: by name unless chosen.
        XCTAssertEqual(TimerPlan.Step(name: "Work", minutes: 25, colour: "green").icon, "laptopcomputer")
        XCTAssertEqual(TimerPlan.Step(name: "Pause", minutes: 5, colour: "blue").icon, "cup.and.saucer")
        XCTAssertEqual(TimerPlan.Step(name: "Read", minutes: 5, colour: "blue").icon, "timer")
        XCTAssertEqual(TimerPlan.Step(name: "Work", minutes: 25, colour: "green", symbol: "pencil").icon, "pencil")
    }

    /// 0.44: his ready-made steps; his own list wins over the name rules; a file without them gets the five.
    func testStepChoices() throws {
        XCTAssertEqual(StepChoice.starters.map { "\($0.name) \($0.minutes) \($0.colour)" },
                       ["Prepare 5 orange", "Work 25 green", "Pause 3 blue", "Movement 2 magenta", "Clean up 5 orange"])
        let pause = StepChoice.starters[2].step()
        XCTAssertTrue(pause.warn); XCTAssertFalse(StepChoice.starters[1].step().warn)
        XCTAssertNotEqual(pause.id, StepChoice.starters[2].step().id)
        var mine = StepChoice.starters; mine[1].colour = "violet"
        XCTAssertEqual(TimerPlan.colour(forName: "work", choices: mine), "violet")
        let old = try JSONDecoder().decode(Library.self, from: Data(#"{"format":7}"#.utf8))
        XCTAssertEqual(old.activeStepChoices.count, 5)
        XCTAssertEqual(StepChoice(name: "  ", minutes: 0, colour: "teal").cleaned().name, "Step")
    }

    /// 0.45: any SF Symbol name is kept, junk is not.
    func testAnySymbolName() {
        XCTAssertTrue(TimerPlan.isSymbolName("figure.strengthtraining.traditional"))
        XCTAssertFalse(TimerPlan.isSymbolName("Bad Name")); XCTAssertFalse(TimerPlan.isSymbolName(""))
        var p = TimerPlan(name: "X", steps: [.init(name: "Work", minutes: 5, colour: "green", symbol: "heart.fill")], symbol: "book.closed")
        p = p.cleaned()
        XCTAssertEqual(p.icon, "book.closed"); XCTAssertEqual(p.steps[0].icon, "heart.fill")
    }

    /// 0.46: links and keys keep an own icon; old files have none.
    func testOwnIconsForLinksAndKeys() throws {
        let l = try JSONDecoder().decode(Link.self, from: Data(#"{"id":"a","name":"Bank","target":"https://x.se"}"#.utf8))
        XCTAssertEqual(l.symbol, "")
        var k = OwnKey(kind: .web, target: "https://x.se", name: "x")
        XCTAssertEqual(k.icon, "globe")
        k.symbol = "banknote"; XCTAssertEqual(k.icon, "banknote")
        let back = try JSONDecoder().decode(OwnKey.self, from: JSONEncoder().encode(k))
        XCTAssertEqual(back.symbol, "banknote")
    }

    /// 0.49.2: what is left of a running plan (the ring and "40 min left" on the Focus timer page).
    func testWhatIsLeft0492() {
        let plan = TimerPlan.starter()   // 5, 25, 5, 25, 5, 5 = 70 min
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        let run = PlanRun(plan: plan, now: t0)
        XCTAssertEqual(run.secondsLeft(now: t0), 4200)
        XCTAssertEqual(run.secondsLeft(now: t0.addingTimeInterval(90)), 4110)
        let skipped = run.skipped(now: t0.addingTimeInterval(60))!   // step 2 starts whole: 25 + 5 + 25 + 5 + 5
        XCTAssertEqual(skipped.secondsLeft(now: t0.addingTimeInterval(60)), 3900)
        XCTAssertEqual(skipped.secondsLeft(now: t0.addingTimeInterval(45)), 3900, "a clock 15 s behind the Skip adds nothing")
        XCTAssertEqual(run.secondsLeft(now: t0.addingTimeInterval(100_000)), 3900, "the step is over but not advanced yet: the later steps still count")
        var last = run; last.index = 5; last.stepEnd = t0
        XCTAssertEqual(last.secondsLeft(now: t0.addingTimeInterval(10)), 0)
        last.index = 99   // an index past the end never crashes
        XCTAssertEqual(last.secondsLeft(now: t0), 0)
        XCTAssertEqual(PlanRun.minutesLeftWords(4200), "70 min left")
        XCTAssertEqual(PlanRun.minutesLeftWords(61), "2 min left")
        XCTAssertEqual(PlanRun.minutesLeftWords(0), "1 min left")
        XCTAssertEqual(PlanRun.minutesLeftWords(185 * 60), "3 h 05 left")
    }

    /// 0.50: Pause and Go on, 5 more minutes, clock times of the coming steps.
    func testPauseMoreMinutesClockTimes050() {
        let plan = TimerPlan.starter()   // 5, 25, 5, 25, 5, 5 = 70 min
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        let run = PlanRun(plan: plan, now: t0)
        XCTAssertFalse(run.isPaused)
        // Pause after 2 minutes: 3 minutes of the step are kept, however long the pause is.
        let p = run.paused(now: t0.addingTimeInterval(120))
        XCTAssertEqual(p.pausedLeft, 180)
        XCTAssertEqual(p.stepLeft(now: t0.addingTimeInterval(9_000)), 180)
        XCTAssertEqual(p.secondsLeft(now: t0.addingTimeInterval(9_000)), 180 + 65 * 60)
        let stood = p.advanced(to: t0.addingTimeInterval(9_000))
        XCTAssertEqual(stood.run.index, 0); XCTAssertTrue(stood.began.isEmpty); XCTAssertFalse(stood.finished)
        XCTAssertNil(p.warningMark(now: t0.addingTimeInterval(9_000)))
        XCTAssertNil(p.endTime(now: t0)); XCTAssertEqual(p.startTimes(now: t0).compactMap { $0 }.count, 0)
        XCTAssertEqual(p.paused(now: t0.addingTimeInterval(500)).pausedLeft, 180, "Pause twice changes nothing")
        // Go on an hour later: the step ends 3 minutes after that.
        let on = p.resumed(now: t0.addingTimeInterval(3_720))
        XCTAssertFalse(on.isPaused)
        XCTAssertEqual(on.stepEnd, t0.addingTimeInterval(3_900))
        XCTAssertEqual(run.resumed(now: t0), run, "Go on without a pause changes nothing")
        // Pause in the last second keeps a second; Skip on a paused plan runs the next step.
        XCTAssertEqual(run.paused(now: t0.addingTimeInterval(9_999)).pausedLeft, 1)
        let skipped = p.skipped(now: t0.addingTimeInterval(200))!
        XCTAssertFalse(skipped.isPaused); XCTAssertEqual(skipped.index, 1)
        // 5 more minutes: the step is 10 minutes, the plan 75, the end 5 minutes later; the saved plan is not touched.
        let more = run.extended(by: 5, now: t0)!
        XCTAssertEqual(more.steps[0].minutes, 10); XCTAssertEqual(more.totalSeconds, 75 * 60)
        XCTAssertEqual(more.stepEnd, run.stepEnd.addingTimeInterval(300))
        XCTAssertEqual(plan.steps[0].minutes, 5)
        XCTAssertEqual(p.extended(by: 5, now: t0)!.pausedLeft, 480, "paused: what is left grows, the clock stays stopped")
        var long = run; long.steps[0].minutes = 598
        XCTAssertEqual(long.extended(by: 5, now: t0)!.steps[0].minutes, 600, "never past 600 minutes")
        long.steps[0].minutes = 600
        XCTAssertNil(long.extended(by: 5, now: t0))
        var warned = run; warned.steps[0].minutes = 20; warned.steps[0].warns = [10, 1]
        warned.stepEnd = t0.addingTimeInterval(1200); warned.warnedIndex = 0; warned.warnedMarks = [1, 10]
        // 30 s left + 5 min = 5:30: "1 minute left" comes again, "10 minutes left" does not (its time is not ahead).
        let again = warned.extended(by: 5, now: t0.addingTimeInterval(1170))!
        XCTAssertEqual(again.warnedMarks, [10])
        XCTAssertNil(again.warningMark(now: t0.addingTimeInterval(1171)))
        XCTAssertEqual(again.warningMark(now: t0.addingTimeInterval(1445)), 1)
        // Clock times: the coming steps start when the ones before them end.
        let times = run.startTimes(now: t0.addingTimeInterval(60))
        XCTAssertEqual(times.map { $0.map { Int($0.timeIntervalSince(t0)) } }, [nil, 300, 1800, 2100, 3600, 3900])
        XCTAssertEqual(run.endTime(now: t0.addingTimeInterval(60)), t0.addingTimeInterval(4200))
        XCTAssertEqual(run.advanced(to: t0.addingTimeInterval(2100)).run.share(now: t0.addingTimeInterval(2100)), 0.5, accuracy: 0.001)
        // A run saved by 0.49 (no pause field) still reads, and a paused one survives saving.
        let e = JSONEncoder(), d = JSONDecoder()
        var old = try! JSONSerialization.jsonObject(with: e.encode(run)) as! [String: Any]
        old.removeValue(forKey: "pausedLeft")
        XCTAssertFalse(try! d.decode(PlanRun.self, from: JSONSerialization.data(withJSONObject: old)).isPaused)
        XCTAssertEqual(try! d.decode(PlanRun.self, from: e.encode(p)).pausedLeft, 180)
    }

    /// 0.49: the editor's start marks, the plan bar, Copy this step and Undo after the bin.
    func testEditorRules049() {
        let steps: [TimerPlan.Step] = [
            .init(name: "Prepare", minutes: 5, colour: "orange"), .init(name: "Work", minutes: 30, colour: "green"),
            .init(name: "Pause", minutes: 1, colour: "blue", note: "Water"), .init(name: "Work", minutes: 60, colour: "green"),
        ]
        XCTAssertEqual(TimerPlan.starts(steps), [0, 5, 35, 36])
        XCTAssertEqual(TimerPlan.startWords(0), "at the start")
        XCTAssertEqual(TimerPlan.startWords(35), "after 35 min")
        XCTAssertEqual(TimerPlan.startWords(185), "after 3 h 05")
        let parts = TimerPlan.barParts(steps, width: 300)
        XCTAssertEqual(parts.reduce(0, +) + 2 * 3, 300, accuracy: 0.001)
        XCTAssertEqual(parts[2], 6, accuracy: 0.001)   // the 1-minute step stays visible
        XCTAssertEqual(parts[3] / parts[1], 2, accuracy: 0.001)   // 60 min is twice as wide as 30
        XCTAssertEqual(TimerPlan.barParts(steps, width: 20), [3.5, 3.5, 3.5, 3.5])   // no room: equal parts
        XCTAssertEqual(TimerPlan.barParts([], width: 300), [])
        let more = TimerPlan.copied(steps, at: 2)
        XCTAssertEqual(more.map(\.name), ["Prepare", "Work", "Pause", "Pause", "Work"])
        XCTAssertEqual(more[3].note, "Water"); XCTAssertNotEqual(more[3].id, more[2].id)
        XCTAssertEqual(TimerPlan.copied(steps, at: 9), steps)
        var fewer = steps; let gone = fewer.remove(at: 1)
        XCTAssertEqual(TimerPlan.putBack(gone, at: 1, in: fewer), steps)
        XCTAssertEqual(TimerPlan.putBack(gone, at: 1, in: steps), steps)   // already there: nothing twice
        XCTAssertEqual(TimerPlan.putBack(gone, at: 9, in: []).count, 1)
    }
}
