import XCTest
@testable import LaunchCore

final class RulesTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_796_198_400)   // 2026-12-02 08:00 UTC

    // MARK: Finding by name

    func testABeginningFitsBetterThanTheMiddle() {
        XCTAssertGreaterThan(Match.score("rem", in: "Reminders"), Match.score("rem", in: "Screen Mirroring"))
        XCTAssertEqual(Match.score("xyz", in: "Reminders"), 0)
    }

    func testFirstLettersAndAccents() {
        XCTAssertGreaterThan(Match.score("fs", in: "Financial Steward"), 0)
        XCTAssertGreaterThan(Match.score("are", in: "Åre trip"), 80)
    }

    func testShortNameComesFirstThenOwnAppsThenWhatWasPickedOften() {
        let notes = Candidate(id: "app:notes", kind: .app, title: "Notes")
        let noteMate = Candidate(id: "app:mate", kind: .app, title: "AMS Note Mate", isOwn: true)
        let link = Candidate(id: "link:1", kind: .link, title: "Weather page", keyword: "no")
        let lines = Ranking.results(typed: "no", candidates: [notes, noteMate, link], uses: Uses(), now: now)
        XCTAssertEqual(lines.map(\.id), ["link:1", "app:notes", "app:mate"])

        let numbers = Candidate(id: "app:numbers", kind: .app, title: "Numbers")
        let news = Candidate(id: "app:news", kind: .app, title: "News")
        var uses = Uses()
        for _ in 0..<5 { uses.note("app:numbers", now: now) }
        XCTAssertEqual(Ranking.results(typed: "n", candidates: [news, numbers], uses: uses, now: now).first?.id, "app:numbers")
    }

    func testNothingTypedShowsWhatWasPickedMost() {
        let a = Candidate(id: "a", kind: .app, title: "Alpha"), b = Candidate(id: "b", kind: .app, title: "Beta")
        var uses = Uses()
        uses.note("b", now: now)
        XCTAssertEqual(Ranking.results(typed: " ", candidates: [a, b], uses: uses, now: now).map(\.id), ["b"])
    }

    func testGroupsKeepTheBestKindFirst() {
        let lines = [Candidate(id: "1", kind: .link, title: "L"), Candidate(id: "2", kind: .app, title: "A"),
                     Candidate(id: "3", kind: .link, title: "L2")]
        let grouped = Ranking.grouped(lines)
        XCTAssertEqual(grouped.map(\.kind), [.link, .app])
        XCTAssertEqual(grouped[0].lines.map(\.id), ["1", "3"])
    }

    func testASnippetFoundByNameStandsBehindAnAppAndPlainLetterGroupsStartOff() {
        let app = Candidate(id: "app:1", kind: .app, title: "Regular Tool")
        let snippet = Candidate(id: "snippet:1", kind: .snippet, title: "Regards", keyword: ";reg")
        XCTAssertEqual(Ranking.results(typed: "reg", candidates: [snippet, app], uses: Uses(), now: now).first?.id, "app:1")
        XCTAssertEqual(Ranking.results(typed: ";reg", candidates: [snippet, app], uses: Uses(), now: now).first?.id, "snippet:1")

        let plain = [Snippet(groupID: "g", name: "Address", keyword: "ad", text: "1 Sample Street")]
        XCTAssertTrue(AlfredImport.startsOff(prefix: "", snippets: plain))
        XCTAssertFalse(AlfredImport.startsOff(prefix: ";", snippets: plain))
        XCTAssertFalse(AlfredImport.startsOff(prefix: "", snippets: [Snippet(groupID: "g", name: "Hash", keyword: ":hash:", text: "#")]))
    }

    // MARK: Two taps on ⌘

    func testTwoColonsFindWhatOneColonFinds() {
        let thumb = Candidate(id: "snippet:t", kind: .snippet, title: "👍 :thumbs up:", keyword: ":thumbs up:")
        let date = Candidate(id: "snippet:d", kind: .snippet, title: "Date", keyword: "::date")
        let all = [thumb, date]
        XCTAssertEqual(Ranking.results(typed: ":thumb", candidates: all, uses: Uses()).map(\.id), ["snippet:t"])
        XCTAssertEqual(Ranking.results(typed: "::thumb", candidates: all, uses: Uses()).map(\.id), ["snippet:t"])
        XCTAssertEqual(Ranking.results(typed: ":::thumb", candidates: all, uses: Uses()).map(\.id), ["snippet:t"])
        // A keyword that really starts with two colons is still found first by two.
        XCTAssertEqual(Ranking.results(typed: "::da", candidates: all, uses: Uses()).first?.id, "snippet:d")
        XCTAssertEqual(Match.oneColon("a::b"), "a::b")
        // Colons alone stay as typed, so "::" lists only the keywords that start with it.
        XCTAssertEqual(Ranking.results(typed: "::", candidates: all, uses: Uses()).map(\.id), ["snippet:d"])
    }

    func testTwoCleanTapsOpenTheBar() {
        var taps = DoubleTap()
        XCTAssertFalse(taps.command(down: true, at: 0.00))
        XCTAssertFalse(taps.command(down: false, at: 0.08))
        XCTAssertFalse(taps.command(down: true, at: 0.20))
        XCTAssertTrue(taps.command(down: false, at: 0.28))
    }

    func testAKeyInBetweenOrASlowTapDoesNot() {
        var taps = DoubleTap()
        _ = taps.command(down: true, at: 0); _ = taps.command(down: false, at: 0.08)
        taps.reset()   // ⌘C
        _ = taps.command(down: true, at: 0.2)
        XCTAssertFalse(taps.command(down: false, at: 0.28))

        var slow = DoubleTap()
        _ = slow.command(down: true, at: 0); _ = slow.command(down: false, at: 0.08)
        _ = slow.command(down: true, at: 1.0)   // too late: counts as a first tap
        XCTAssertFalse(slow.command(down: false, at: 1.08))
    }

    // MARK: Snippet keywords while typing

    func testKeywordIsNoticedAndSaysHowMuchToErase() {
        var e = Expander(keywords: [(";reg", "s1"), ("addr", "s2"), ("addr2", "s3")])
        XCTAssertNil(e.type("hello "))
        XCTAssertNil(e.type(";re"))
        XCTAssertEqual(e.type("g"), Expander.Hit(snippetID: "s1", erase: 4))
    }

    func testAWordKeywordOnlyCountsAtTheStartOfAWord() {
        var e = Expander(keywords: [("addr", "s2"), (";x", "s9")])
        XCTAssertNil(e.type("roadaddr"))
        e.reset()
        XCTAssertEqual(e.type("my addr")?.snippetID, "s2")
        XCTAssertEqual(e.type("word;x")?.snippetID, "s9")   // a keyword that starts with a sign fires anywhere
    }

    func testBackspaceAndResetAreFollowed() {
        var e = Expander(keywords: [(";reg", "s1")])
        _ = e.type(";rex"); e.backspace()
        XCTAssertEqual(e.type("g")?.snippetID, "s1")
        _ = e.type(";re"); e.reset()
        XCTAssertNil(e.type("g"))
    }

    func testOnlyGroupsThatAreOnAndSnippetsThatExpandCount() {
        var lib = Demo.library()
        lib.groups[1].isOn = false                       // "Signs" off
        lib.snippets[0].auto = false                     // "Kind regards" only from the bar
        var e = Expander(library: lib)
        XCTAssertNil(e.type("!!cmd"))
        XCTAssertNil(e.type(" ;reg"))
        XCTAssertEqual(e.type(" ;today")?.snippetID, "demo-3")
    }

    // MARK: Placeholders

    func testDatesShiftAndTakeAForm() {
        var cal = Calendar(identifier: .gregorian)
        let utc = TimeZone(identifier: "UTC")!
        cal.timeZone = utc
        let us = Locale(identifier: "en_US_POSIX")
        let r = Placeholders.render("{date:yyyy-MM-dd} / {date +1d:yyyy-MM-dd} / {date -1M +2y:yyyy-MM} / {time +30m:HH:mm}",
                                    now: now, locale: us, calendar: cal, timeZone: utc)
        XCTAssertEqual(r.text, "2026-12-02 / 2026-12-03 / 2028-11 / 08:30")
        let tz = TimeZone(identifier: "Europe/Stockholm")!
        let iso = Placeholders.render("{date} {date:long} {datetime}", now: now, locale: Locale(identifier: "sv_SE"), timeZone: tz).text
        XCTAssertTrue(iso.hasPrefix(Placeholders.render("{date:yyyy-MM-dd}", now: now, timeZone: tz).text + " "), iso)   // always 2026-12-15
        XCTAssertEqual(Placeholders.render("{date +1x}", now: now).text, "{date +1x}")   // not understood: left alone
    }

    func testClipboardCursorAndFillIn() {
        let text = "Hello {ask:Name}, see {clipboard}.{cursor} Bye {ask:Name} {ask: City }"
        XCTAssertEqual(Placeholders.fields(in: text), ["Name", "City"])
        let r = Placeholders.render(text, clipboard: "the note", answers: ["Name": "Alex", "City": "Exampletown"])
        XCTAssertEqual(r.text, "Hello Alex, see the note. Bye Alex Exampletown")
        XCTAssertEqual(r.cursorBack, " Bye Alex Exampletown".count)
        XCTAssertNil(Placeholders.render("plain").cursorBack)
    }

    func testTypingPlanSplitsLongTextAndLines() {
        let steps = TypingPlan.steps(for: String(repeating: "a", count: 25) + "\nb")
        XCTAssertEqual(steps, [.text(String(repeating: "a", count: 20)), .text("aaaaa"), .newLine, .text("b")])
    }

    // MARK: The file

    private func tempFolder() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("launch-mate-test-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testSaveKeepsASafetyCopyAndADatedCopy() throws {
        let store = LibraryStore(folder: tempFolder())
        var lib = Demo.library()
        try store.save(lib, now: now)
        lib.links[0].name = "Changed"
        try store.save(lib, now: now)
        XCTAssertEqual(store.load().library, lib)
        XCTAssertEqual(try Library.decode(Data(contentsOf: store.backup)).links[0].name, "Reading list")
        XCTAssertEqual(store.dailyCopyNames().count, 1)
    }

    func testADamagedFileIsPutAsideAndTheSafetyCopyUsed() throws {
        let store = LibraryStore(folder: tempFolder())
        try store.save(Demo.library(), now: now)
        try store.save(Demo.library(), now: now)
        try Data("{ not a file".utf8).write(to: store.file)
        let loaded = store.load(now: now)
        XCTAssertEqual(loaded.source, .safetyCopy)
        XCTAssertNotNil(loaded.setAside)
        XCTAssertEqual(loaded.library?.groups.count, 2)
    }

    func testAnEmptyLibraryNeverReplacesAGoodOneAndAWrongKindOfValueIsNoticed() throws {
        let store = LibraryStore(folder: tempFolder())
        try store.save(Demo.library(), now: now)
        XCTAssertThrowsError(try store.save(Library(), now: now))
        XCTAssertThrowsError(try Library.decode(Data(#"{"groups": "oops"}"#.utf8)))
        // A field that is missing gets its default; removed things keep their date to the thousandth of a second.
        var lib = try Library.decode(Data(#"{"groups":[{"id":"g"}],"snippets":[{"id":"s","groupID":"g"}]}"#.utf8))
        XCTAssertTrue(lib.snippets[0].auto)
        lib.snippets[0].removedAt = Date(timeIntervalSince1970: 1_796_198_400.123)
        let back = try Library.decode(lib.encoded())
        XCTAssertEqual(back.snippets[0].removedAt!.timeIntervalSince1970, 1_796_198_400.123, accuracy: 0.0005)
        XCTAssertTrue(back.activeSnippets.isEmpty)
    }

    func testSettingsJumpFollowsTheChosenLine() {
        XCTAssertEqual(SettingsJump.page(forLineID: "snippet:abc"), "snippets")
        XCTAssertEqual(SettingsJump.page(forLineID: "link:x"), "links")
        XCTAssertEqual(SettingsJump.page(forLineID: "search:search-google:cats"), "searches")
        XCTAssertEqual(SettingsJump.page(forLineID: "searchhint:search-google"), "searches")
        XCTAssertNil(SettingsJump.page(forLineID: "/Applications/Safari.app"))
        XCTAssertNil(SettingsJump.page(forLineID: nil))
    }

    func testNumberKeyTakesAResultWhileSearching() {
        XCTAssertEqual(NumberKey.target(number: 1, searching: false, resultCount: 5), .page(0))
        XCTAssertEqual(NumberKey.target(number: 3, searching: true, resultCount: 5), .result(2))
        XCTAssertEqual(NumberKey.target(number: 6, searching: true, resultCount: 5), .nothing)
        XCTAssertEqual(NumberKey.target(number: 0, searching: true, resultCount: 5), .nothing)
    }
}
