import XCTest
@testable import LaunchCore

final class SyncTests: XCTestCase {
    let t1 = Date(timeIntervalSince1970: 1_800_000_000)
    let t2 = Date(timeIntervalSince1970: 1_800_000_100)
    let t3 = Date(timeIntervalSince1970: 1_800_000_200)

    func lib(_ snippets: [Snippet] = [], offApps: [String] = [], offAt: Date? = nil) -> Library {
        Library(groups: [SnippetGroup(id: "g", name: "G", colour: "blue")], snippets: snippets, offApps: offApps, offAppsChangedAt: offAt)
    }
    func snip(_ id: String, _ text: String, at: Date? = nil, removed: Date? = nil) -> Snippet {
        Snippet(id: id, groupID: "g", name: id, keyword: id, text: text, removedAt: removed, changedAt: at)
    }

    func testStampedMarksOnlyChangedAndNew() {
        let old = lib([snip("a", "one", at: t1), snip("b", "two", at: t1)])
        var new = old
        new.snippets[0].text = "uno"
        new.snippets.append(snip("c", "three"))
        let s = new.stamped(after: old, now: t2)
        XCTAssertEqual(s.snippets[0].changedAt, t2)
        XCTAssertEqual(s.snippets[1].changedAt, t1)
        XCTAssertEqual(s.snippets[2].changedAt, t2)
        XCTAssertNil(s.groups[0].changedAt)
        XCTAssertNil(s.offAppsChangedAt)
        var off = old; off.offApps = ["com.example.x"]
        XCTAssertEqual(off.stamped(after: old, now: t3).offAppsChangedAt, t3)
    }

    func testNewerWinsBothWays() {
        let a = lib([snip("a", "old", at: t1)]), b = lib([snip("a", "new", at: t2)])
        XCTAssertEqual(Library.merged(base: a, with: b).snippets[0].text, "new")
        XCTAssertEqual(Library.merged(base: b, with: a).snippets[0].text, "new")
        let nilStamp = lib([snip("a", "unstamped")])
        XCTAssertEqual(Library.merged(base: nilStamp, with: a).snippets[0].text, "old")
    }

    func testRemovedBeatsOlderLive() {
        let live = lib([snip("a", "x", at: t1)]), gone = lib([snip("a", "x", at: t2, removed: t2)])
        XCTAssertNotNil(Library.merged(base: live, with: gone).snippets[0].removedAt)
        XCTAssertNotNil(Library.merged(base: gone, with: live).snippets[0].removedAt)
    }

    func testOneSidedSurviveAndOrderFollowsBase() {
        let a = lib([snip("a", "1", at: t1), snip("b", "2", at: t1)])
        let b = lib([snip("c", "3", at: t1), snip("b", "2", at: t1), snip("d", "4", at: t1)])
        XCTAssertEqual(Library.merged(base: a, with: b).snippets.map(\.id), ["a", "b", "c", "d"])
        XCTAssertEqual(Library.merged(base: b, with: a).snippets.map(\.id), ["c", "b", "d", "a"])
    }

    func testTieIsTheSameWhicheverIsBase() {
        let a = lib([snip("a", "apple", at: t1)]), b = lib([snip("a", "banana", at: t1)])
        XCTAssertEqual(Library.merged(base: a, with: b).snippets[0].text, Library.merged(base: b, with: a).snippets[0].text)
    }

    func testOffApps() {
        let a = lib(offApps: ["x", "y"], offAt: t1), b = lib(offApps: ["z"], offAt: t2)
        XCTAssertEqual(Library.merged(base: a, with: b).offApps, ["z"])
        XCTAssertEqual(Library.merged(base: b, with: a).offApps, ["z"])
        XCTAssertEqual(Library.merged(base: a, with: b).offAppsChangedAt, t2)
        let u = Library.merged(base: lib(offApps: ["x", "y"]), with: lib(offApps: ["y", "z"]))
        XCTAssertEqual(u.offApps, ["x", "y", "z"])
    }

    func testMergeWithSelfAndFormat() {
        let x = lib([snip("a", "1", at: t1), snip("b", "2")], offApps: ["q"], offAt: t1)
        XCTAssertEqual(Library.merged(base: x, with: x), x)
        var old = x; old.format = 1
        XCTAssertEqual(Library.merged(base: old, with: x).format, Library.currentFormat)
        XCTAssertEqual(Library.merged(base: x, with: old).format, Library.currentFormat)
    }

    func testHoldsNothing() {
        var l = Library.starter()
        XCTAssertTrue(l.holdsNothing)
        l.format = 1
        XCTAssertTrue(l.holdsNothing)
        l.snippets.append(snip("a", "x"))
        XCTAssertFalse(l.holdsNothing)
    }

    func testOldFileStillDecodes() throws {
        let json = """
        {"groups":[{"id":"g","name":"G","colour":"blue","isOn":true}],
         "snippets":[{"id":"a","groupID":"g","name":"A","keyword":"a","text":"hi","auto":true}],
         "links":[],"shortNames":[],"offApps":[]}
        """
        let l = try Library.decode(Data(json.utf8))
        XCTAssertEqual(l.format, 1)
        XCTAssertNil(l.snippets[0].changedAt)
        XCTAssertNil(l.offAppsChangedAt)
        XCTAssertEqual(l.searches.count, WebSearch.starters.count)
    }
}
