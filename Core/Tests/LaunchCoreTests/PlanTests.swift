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
        XCTAssertEqual(Library.currentFormat, 5)
        XCTAssertEqual(Library.merged(base: Library.starter(), with: back).activePlans.map(\.name), ["Focus block"])
    }
}
