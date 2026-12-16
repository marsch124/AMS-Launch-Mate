import XCTest
@testable import LaunchCore

final class KeywordIdeasTests: XCTestCase {
    func testFreeKeywordsNearATakenOne() {
        let g = SnippetGroup(id: "g", name: "Mine", colour: "blue")
        let old = Snippet(id: "a", groupID: g.id, name: "Archive this", keyword: "xat", text: "one")
        let blocker = Snippet(id: "b", groupID: g.id, name: "Other", keyword: "xac", text: "two")
        let new = Snippet(id: "n", groupID: g.id, name: "Can we archive this?", keyword: "xat", text: "")
        let lib = Library(groups: [g], snippets: [old, blocker])

        let ideas = KeywordIdeas.free(for: new, in: lib)
        XCTAssertEqual(ideas, ["xxat", "xaw", "xaa"])   // xac is taken, so it is skipped
        // Never one that starts with the taken keyword: "xat" would fire first.
        XCTAssertFalse(ideas.contains { $0.hasPrefix("xat") })
        XCTAssertEqual(KeywordIdeas.free(for: Snippet(id: "e", groupID: g.id, name: "x", keyword: "", text: ""), in: lib), [])
    }

    func testAKeywordThatStartsWithAnotherIsFound() {
        let g = SnippetGroup(id: "g", name: "Mine", colour: "blue")
        let old = Snippet(id: "a", groupID: g.id, name: "Archive this", keyword: "xat", text: "one")
        let lib = Library(groups: [g], snippets: [old])
        func new(_ k: String, auto: Bool = true) -> Snippet {
            var s = Snippet(id: "n", groupID: g.id, name: "New", keyword: k, text: ""); s.auto = auto; return s
        }
        XCTAssertEqual(KeywordIdeas.shadow(of: new("xat2"), in: lib), .init(name: "Archive this", typed: "xat", mineIsLonger: true))
        XCTAssertEqual(KeywordIdeas.shadow(of: new("xa"), in: lib), .init(name: "Archive this", typed: "xat", mineIsLonger: false))
        XCTAssertNil(KeywordIdeas.shadow(of: new("xat"), in: lib))          // equal = the "already used" rule
        XCTAssertNil(KeywordIdeas.shadow(of: new("xbt"), in: lib))
        XCTAssertNil(KeywordIdeas.shadow(of: new("xat2", auto: false), in: lib))   // bar only never fires
    }
}
