import XCTest
@testable import LaunchCore

final class AMSAppsTests: XCTestCase {
    func testKeywordsAreTwoLettersAndNeverTwice() {
        var lib = Library.starter()
        AMSApps.sync(&lib, appNames: ["AMS Deck Mate", "AMS Dictation Companion", "AMS Mic Check", "AMS Mail Companion", "AMS Workouts"])
        let typed = lib.activeSnippets.compactMap { lib.typedKeyword(of: $0) }
        XCTAssertEqual(Set(typed).count, 5)
        XCTAssertTrue(typed.allSatisfy { $0.count == 5 && $0.hasPrefix("ams") })
        XCTAssertEqual(lib.snippets.first { $0.name == "AMS Deck Mate" }?.keyword, "dm")
        XCTAssertEqual(lib.snippets.first { $0.name == "AMS Workouts" }?.keyword, "wo")
    }

    func testANewAppIsAddedOnceAndARemovedOneStaysGone() {
        var lib = Library.starter()
        AMSApps.sync(&lib, appNames: ["AMS Deck Mate"])
        XCTAssertFalse(AMSApps.sync(&lib, appNames: ["AMS Deck Mate"]))
        XCTAssertTrue(AMSApps.sync(&lib, appNames: ["AMS Deck Mate", "AMS Fan Menu"]))
        let i = lib.snippets.firstIndex { $0.name == "AMS Fan Menu" }!
        lib.snippets[i].removedAt = Date()
        XCTAssertFalse(AMSApps.sync(&lib, appNames: ["AMS Deck Mate", "AMS Fan Menu"]))
        XCTAssertEqual(lib.snippets.count, 2)
    }

    func testLinesFromBeforeGetAKeywordAndOtherAppsAreIgnored() {
        var lib = Library.starter()
        lib.groups.append(SnippetGroup(id: AMSApps.groupID, name: "AMS apps", colour: "red"))
        lib.snippets.append(Snippet(id: "ams-app-deck-mate", groupID: AMSApps.groupID, name: "AMS Deck Mate", keyword: "", text: "AMS Deck Mate", auto: false))
        AMSApps.sync(&lib, appNames: ["Safari", "AMS Tidy Bar (web)"])
        XCTAssertEqual(lib.group(AMSApps.groupID)?.prefix, "ams")
        XCTAssertEqual(lib.snippets.first?.keyword, "dm")
        XCTAssertEqual(lib.snippets.count, 1)
    }
}
