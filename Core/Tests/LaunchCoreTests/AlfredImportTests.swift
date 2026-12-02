import XCTest
@testable import LaunchCore

final class AlfredImportTests: XCTestCase {
    private func json(_ body: [String: Any]) -> Data {
        try! JSONSerialization.data(withJSONObject: ["alfredsnippet": body])
    }
    private func plistData(_ dict: [String: Any]) -> Data {
        try! PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
    }
    private func workflow(name: String = "Weather", url: String? = nil, paths: [String]? = nil,
                          argType: Int = 2, title: String = "Weather page") -> Data {
        var objects: [[String: Any]] = [
            ["uid": "K1", "type": "alfred.workflow.input.keyword",
             "config": ["keyword": "wx", "text": title, "subtext": "", "argumenttype": argType]],
            ["uid": "S1", "type": "alfred.workflow.output.speak", "config": [:]],
        ]
        var conns: [[String: Any]] = [["destinationuid": "S1"]]
        if let url { objects.append(["uid": "A1", "type": "alfred.workflow.action.openurl", "config": ["url": url]]); conns.append(["destinationuid": "A1"]) }
        if let paths { objects.append(["uid": "A2", "type": "alfred.workflow.action.launchfiles", "config": ["paths": paths]]); conns.append(["destinationuid": "A2"]) }
        return plistData(["name": name, "objects": objects, "connections": ["K1": conns]])
    }

    func testSnippetParsing() {
        let s = AlfredImport.snippet(json: json(["snippet": "Kind regards,\n{cursor}", "uid": "U1", "name": "Kind regards", "keyword": "kr", "dontautoexpand": true]), groupID: "g")
        XCTAssertEqual(s?.id, "alfred-U1")
        XCTAssertEqual(s?.auto, false)
        XCTAssertEqual(s?.text, "Kind regards,\n{cursor}")
        let t = AlfredImport.snippet(json: json(["snippet": "x", "uid": "U2", "name": "n", "keyword": "k"]), groupID: "g")
        XCTAssertEqual(t?.auto, true)
    }

    func testNonSnippetJSONIsNil() {
        XCTAssertNil(AlfredImport.snippet(json: Data(#"{"other":1}"#.utf8), groupID: "g"))
        XCTAssertNil(AlfredImport.snippet(json: Data("nope".utf8), groupID: "g"))
    }

    func testAffixes() {
        let p = plistData(["snippetkeywordprefix": "::", "snippetkeywordsuffix": ";"])
        XCTAssertEqual(AlfredImport.affixes(infoPlist: p).prefix, "::")
        XCTAssertEqual(AlfredImport.affixes(infoPlist: p).suffix, ";")
        XCTAssertEqual(AlfredImport.affixes(infoPlist: nil).prefix, "")
        XCTAssertEqual(AlfredImport.affixes(infoPlist: plistData([:])).suffix, "")
    }

    func testKeywordToOpenURL() {
        let l = AlfredImport.links(workflowPlist: workflow(url: "https://example.com/weather"), folderName: "user.workflow.X")
        XCTAssertEqual(l, [Link(id: "alfred-link-user.workflow.X-K1", name: "Weather page", keyword: "wx", target: "https://example.com/weather")])
    }

    func testLaunchFiles() {
        let l = AlfredImport.links(workflowPlist: workflow(paths: ["/tmp/Alpha", "/tmp/Beta.txt"], title: ""), folderName: "f")
        XCTAssertEqual(l.map(\.target), ["/tmp/Alpha", "/tmp/Beta.txt"])
        XCTAssertEqual(l.map(\.name), ["Alpha", "Beta.txt"])
        XCTAssertEqual(l.map(\.id), ["alfred-link-f-K1-0", "alfred-link-f-K1-1"])
    }

    func testQueryWorkflowGivesNoLink() {
        XCTAssertTrue(AlfredImport.links(workflowPlist: workflow(url: "https://example.com/?q={query}"), folderName: "f").isEmpty)
        XCTAssertTrue(AlfredImport.links(workflowPlist: workflow(url: "https://example.com", argType: 0), folderName: "f").isEmpty)
        XCTAssertEqual(AlfredImport.workflowName(workflow(name: "Search tool")), "Search tool")
    }

    func testClipboardRewrite() {
        let s = AlfredImport.snippet(json: json(["snippet": "a {clipboard:2} b {clipboard} {date +1d}", "uid": "U3", "name": "n", "keyword": ""]), groupID: "g")
        XCTAssertEqual(s?.text, "a {clipboard} b {clipboard} {date +1d}")
    }

    private func makeFolder() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("alfred-test-\(UUID().uuidString)")
        let fm = FileManager.default
        func write(_ data: Data, _ path: String) throws {
            let url = root.appendingPathComponent(path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
        }
        try write(json(["snippet": "Hi", "uid": "A", "name": "Zeta", "keyword": "z"]), "snippets/Mail/Zeta [A].json")
        try write(json(["snippet": "Yo", "uid": "B", "name": "alpha", "keyword": "a"]), "snippets/Mail/alpha [B].json")
        try write(plistData(["snippetkeywordprefix": "::", "snippetkeywordsuffix": ""]), "snippets/Mail/info.plist")
        try write(json(["snippet": "smile", "uid": "C", "name": "Smile", "keyword": "s"]), "snippets/Emoji Pack/Smile [C].json")
        try write(workflow(url: "https://example.com/weather"), "workflows/user.workflow.1/info.plist")
        try write(workflow(name: "Search tool", url: "https://example.com/?q={query}"), "workflows/user.workflow.2/info.plist")
        return root
    }

    func testReadWithAndWithoutEmoji() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let all = AlfredImport.read(preferences: root, includeEmoji: true)
        XCTAssertEqual(all.groups.map(\.name), ["Emoji Pack", "Mail"])
        XCTAssertEqual(all.snippets.count, 3)
        let mail = AlfredImport.read(preferences: root, includeEmoji: false)
        XCTAssertEqual(mail.groups.map(\.name), ["Mail"])
        XCTAssertEqual(mail.groups[0].prefix, "::")
        XCTAssertEqual(mail.snippets.map(\.name), ["alpha", "Zeta"])
        XCTAssertEqual(mail.links.count, 1)
        XCTAssertEqual(mail.skipped, ["Search tool"])
    }

    func testMergeTwiceAddsNothing() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let found = AlfredImport.read(preferences: root, includeEmoji: true)
        let first = AlfredImport.merge(found, into: Library.starter())
        XCTAssertEqual(first.added, AlfredImport.Counts(groups: 2, snippets: 3, links: 1))
        XCTAssertEqual(Set(first.library.groups.map(\.colour)).count, 3)
        let second = AlfredImport.merge(found, into: first.library)
        XCTAssertEqual(second.added, AlfredImport.Counts())
        XCTAssertEqual(second.library, first.library)
    }

    func testMergeKeepsRemovedSnippetRemoved() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let found = AlfredImport.read(preferences: root, includeEmoji: false)
        var lib = AlfredImport.merge(found, into: Library()).library
        lib.snippets[0].removedAt = Date()
        let again = AlfredImport.merge(found, into: lib)
        XCTAssertEqual(again.added, AlfredImport.Counts())
        XCTAssertNotNil(again.library.snippets[0].removedAt)
    }
}
