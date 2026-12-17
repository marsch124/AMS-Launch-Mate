import XCTest
@testable import LaunchCore

final class DeskTests: XCTestCase {
    func testOldFileHasNoDesksAndNewFormatIs4() throws {
        let old = #"{"format":3,"groups":[],"snippets":[],"links":[],"shortNames":[],"offApps":[]}"#
        XCTAssertEqual(try Library.decode(Data(old.utf8)).desks, [])
        XCTAssertGreaterThanOrEqual(Library.currentFormat, 4)   // 5 since 0.38 (plans)
    }

    func testDesksMergeNewerWins() {
        var a = Library(); var b = Library()
        let d = DeskSetup(id: "d1", name: "Work")
        a.desks = [d]; b.desks = [d]
        a.desks[0].changedAt = Date(timeIntervalSince1970: 10)
        b.desks[0].name = "Studio"; b.desks[0].changedAt = Date(timeIntervalSince1970: 20)
        XCTAssertEqual(Library.merged(base: a, with: b).desks.first?.name, "Studio")
    }

    func testSummaryAndLine() {
        let d = DeskSetup(name: "Work", iPad: .extended, side: .right, brightness: 60,
                          apps: [.init(path: "/Applications/Mail.app", onIPad: true), .init(path: "/Applications/Notes.app")])
        XCTAssertEqual(d.summary, "iPad extended, right · brightness 60 % · 2 apps (1 on the iPad)")
        XCTAssertEqual(d.candidate.title, "Desk: Work")
        XCTAssertEqual(Ranking.results(typed: "desk", candidates: [d.candidate, DeskSetup.newLine], uses: Uses()).count, 2)
    }

    func testBrightnessTyped() {
        XCTAssertEqual(BrightnessAsk.level(from: "bright 40"), 40)
        XCTAssertEqual(BrightnessAsk.level(from: "Brightness 75 %"), 75)
        XCTAssertEqual(BrightnessAsk.level(from: "bri 100"), 100)
        XCTAssertNil(BrightnessAsk.level(from: "bright 140"))
        XCTAssertNil(BrightnessAsk.level(from: "br 40"))
        XCTAssertTrue(BrightnessAsk.asked("bright"))
        XCTAssertFalse(BrightnessAsk.asked("bring"))
    }

    func testIPadLinesFoundByTheirWords() {
        let lines = MacAction.all(cleanShot: false).map(\.candidate)
        for (typed, title) in [("ipadmirror", "iPad shows the Mac screen"), ("ipadwin", "Move this window to the iPad"),
                               ("ipadleft", "iPad screen left of the Mac"), ("ipadright", "iPad screen right of the Mac")] {
            XCTAssertEqual(Ranking.results(typed: typed, candidates: lines, uses: Uses()).first?.title, title, typed)
        }
    }

    func testPlacesAndRememberedParts() {
        let area = CGRect(x: 0, y: 80, width: 1500, height: 900)
        XCTAssertEqual(DeskSetup.Place.leftHalf.rect(in: area, remembered: nil), CGRect(x: 0, y: 80, width: 750, height: 900))
        XCTAssertEqual(DeskSetup.Place.rightTwoThirds.rect(in: area, remembered: nil), CGRect(x: 500, y: 80, width: 1000, height: 900))
        XCTAssertNil(DeskSetup.Place.leave.rect(in: area, remembered: nil))
        let window = CGRect(x: 150, y: 170, width: 750, height: 450)
        let parts = DeskSetup.Place.parts(of: window, in: area)
        XCTAssertEqual(parts, [0.1, 0.1, 0.5, 0.5])
        XCTAssertEqual(DeskSetup.Place.remembered.rect(in: area, remembered: parts), window)
    }

    func testOldDeskAppStartsWhereItOpens() throws {
        let json = #"{"id":"d","name":"Work","apps":[{"path":"/Applications/Mail.app","onIPad":true}]}"#
        let d = try JSONDecoder().decode(DeskSetup.self, from: Data(json.utf8))
        XCTAssertEqual(d.apps.first?.place, .leave)
        XCTAssertTrue(d.apps[0].needsWindow(iPadExtended: true))
        XCTAssertFalse(d.apps[0].needsWindow(iPadExtended: false))
    }
}
