import XCTest
@testable import LaunchCore

final class BarLaneTests: XCTestCase {
    func testWordsInsideSnippetTextFindItBelowNameMatches() {
        let named = Candidate(id: "snippet:a", kind: .snippet, title: "Invoice thanks", body: "Dear all")
        let inText = Candidate(id: "snippet:b", kind: .snippet, title: "Greeting", body: "Please pay the invoice today")
        let fuzzy = Candidate(id: "snippet:c", kind: .snippet, title: "Imagine vivid cats", body: "")
        let r = Ranking.results(typed: "invoice", candidates: [inText, named], uses: Uses())
        XCTAssertEqual(r.map(\.id), ["snippet:a", "snippet:b"])
        // below even the weakest name match
        let weak = Ranking.worth(fuzzy, typed: "ivc", uses: Uses(), now: Date())
        XCTAssertGreaterThan(weak, Ranking.worth(inText, typed: "invoice", uses: Uses(), now: Date()))
        // fewer than 3 letters: no text match
        XCTAssertTrue(Ranking.results(typed: "pa", candidates: [inText], uses: Uses()).isEmpty)
        // an app is not found by a body
        XCTAssertTrue(Ranking.results(typed: "invoice", candidates: [Candidate(id: "app:x", kind: .app, title: "X", body: "invoice")], uses: Uses()).isEmpty)
    }

    func testBackspaceAfterExpansionUndoesOnlyPlainKeywordExpansions() {
        let plain = UndoExpansion.memory(typed: ";reg", snippetText: "Kind regards", rendered: Rendered(text: "Kind regards"), byKeyword: true)
        XCTAssertEqual(plain?.typed, ";reg")
        XCTAssertEqual(plain?.eraseAfterBackspace, 11)
        XCTAssertNil(UndoExpansion.memory(typed: ";reg", snippetText: "Hi", rendered: Rendered(text: "Hi"), byKeyword: false))
        XCTAssertNil(UndoExpansion.memory(typed: ";c", snippetText: "a{cursor}b", rendered: Rendered(text: "ab", cursorBack: 1), byKeyword: true))
        XCTAssertNil(UndoExpansion.memory(typed: ";a", snippetText: "{ask:Name}", rendered: Rendered(text: "Bo"), byKeyword: true))
        XCTAssertTrue(UndoExpansion.shouldUndo(plain, backspace: true, withModifiers: false, enabled: true))
        XCTAssertFalse(UndoExpansion.shouldUndo(plain, backspace: false, withModifiers: false, enabled: true))
        XCTAssertFalse(UndoExpansion.shouldUndo(plain, backspace: true, withModifiers: true, enabled: true))
        XCTAssertFalse(UndoExpansion.shouldUndo(plain, backspace: true, withModifiers: false, enabled: false))
        XCTAssertFalse(UndoExpansion.shouldUndo(nil, backspace: true, withModifiers: false, enabled: true))
        // ↑ recall
        XCTAssertEqual(LastText.hint("invoice 2026"), "↑ last: invoice 2026")
        XCTAssertEqual(LastText.hint(String(repeating: "a", count: 30)), "↑ last: " + String(repeating: "a", count: 24) + "…")
        XCTAssertTrue(LastText.recalls(typed: "", arrowUsed: false, last: "x"))
        XCTAssertFalse(LastText.recalls(typed: "", arrowUsed: true, last: "x"))
        XCTAssertFalse(LastText.recalls(typed: "", arrowUsed: false, last: " "))
    }

    func testHiddenLinesAreFilteredAndOnlyMacLinesCanBeHidden() throws {
        let app = Candidate(id: "app:/Applications/Safari.app", kind: .app, title: "Safari")
        let page = Candidate(id: "action:settings.bluetooth", kind: .command, title: "Bluetooth")
        let own = MacAction.ownSettings.candidate
        let snippet = Candidate(id: "snippet:1", kind: .snippet, title: "Reg")
        XCTAssertTrue(HiddenLines.canHide(app) && HiddenLines.canHide(page))
        XCTAssertFalse(HiddenLines.canHide(own) || HiddenLines.canHide(snippet))
        var h = HiddenLines()
        XCTAssertTrue(h.hide(app)); XCTAssertTrue(h.hide(page)); XCTAssertFalse(h.hide(snippet)); XCTAssertFalse(h.hide(own))
        XCTAssertEqual(h.items.map(\.kind), ["App", "System Settings page"])
        XCTAssertEqual(h.filter([app, page, own, snippet]).map(\.id), [own.id, snippet.id])
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("hidden-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try h.save(to: folder)
        XCTAssertEqual(HiddenLines.load(from: folder).ids, h.ids)
        h.bringBack(id: app.id)
        XCTAssertEqual(h.filter([app]).count, 1)
    }

    // Lines made from what is typed (Quit …, Add to PARAGON …, Bluetooth) are never hidden (review 0.19).
    func testTypedLinesCannotBeHidden() {
        for id in ["quit:com.apple.Safari", "para:add", "bt:connect:x"] {
            XCTAssertFalse(HiddenLines.canHide(Candidate(id: id, kind: .command, title: "x")))
        }
        XCTAssertTrue(HiddenLines.canHide(Candidate(id: "cmd2:eject", kind: .command, title: "Eject all disks")))
    }
}
