import XCTest
@testable import LaunchCore

final class FilesTests: XCTestCase {
    func testWhatTheTypedTextAsks() {
        XCTAssertEqual(FileQuery.parse(" tax"), .name("tax"))
        XCTAssertEqual(FileQuery.parse(" "), .name(""))
        XCTAssertEqual(FileQuery.parse("in apple cake"), .inside("apple cake"))
        XCTAssertEqual(FileQuery.parse("~"), .path(folder: "~/", rest: ""))
        XCTAssertEqual(FileQuery.parse("~/Documents/Tra"), .path(folder: "~/Documents/", rest: "Tra"))
        XCTAssertEqual(FileQuery.parse("/Applications/"), .path(folder: "/Applications/", rest: ""))
        XCTAssertNil(FileQuery.parse("tax"))
        XCTAssertNil(FileQuery.parse("5 km in mi"))
        XCTAssertNil(FileQuery.parse("india"))
    }

    func testPlacesAreShownShort() {
        XCTAssertEqual(FilePlace.folder(of: "/Users/alex/Documents/Travel/Plan.pages", home: "/Users/alex"), "~/Documents/Travel")
        XCTAssertEqual(FilePlace.short("/Users/alex", home: "/Users/alex"), "~")
        XCTAssertEqual(FilePlace.short("/Volumes/Disk/a.txt", home: "/Users/alex"), "/Volumes/Disk/a.txt")
        XCTAssertEqual(FilePlace.friendly("~/Library/Mobile Documents/com~apple~CloudDocs/Notes"), "iCloud Drive/Notes")
    }

    func testNoiseIsLeftOut() {
        XCTAssertTrue(FilePlace.isNoise("/Users/alex/Library/Caches/plan.txt"))
        XCTAssertTrue(FilePlace.isNoise("/Users/alex/.config/plan.txt"))
        XCTAssertTrue(FilePlace.isNoise("/Applications/Notes.app/Contents/plan.txt"))
        XCTAssertFalse(FilePlace.isNoise("/Applications/Notes.app"))
        XCTAssertFalse(FilePlace.isNoise("/Users/alex/Library/Mobile Documents/com~apple~CloudDocs/plan.txt"))
        XCTAssertFalse(FilePlace.isNoise("/Users/alex/Documents/plan.txt"))
    }

    func testBestNameFirstThenLastOpened() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let hits = [
            FileHit(path: "/Users/alex/Old/My plan notes.txt", lastUsed: now.addingTimeInterval(-3600)),
            FileHit(path: "/Users/alex/Docs/Plan.pages", lastUsed: now.addingTimeInterval(-400 * 86_400)),
            FileHit(path: "/Users/alex/Docs/Plan B.pages", lastUsed: now.addingTimeInterval(-3600)),
            FileHit(path: "/Users/alex/Docs/Budget.numbers", lastUsed: now),
            FileHit(path: "/Users/alex/Library/Caches/plan.tmp", lastUsed: now),
        ]
        let out = FileRanking.byName(hits, words: ["plan"], now: now).map(\.name)
        // A file opened an hour ago stands before the same-named one not opened for over a year.
        XCTAssertEqual(out, ["Plan B.pages", "Plan.pages", "My plan notes.txt"])
        // Every word must be in the name.
        XCTAssertEqual(FileRanking.byName(hits, words: ["plan", "notes"], now: now).map(\.name), ["My plan notes.txt"])
    }

    func testInsideAFolder() {
        let e = [FileHit(path: "/a/Travel", isFolder: true), FileHit(path: "/a/trains.txt"), FileHit(path: "/a/Old travel.txt"),
                 FileHit(path: "/a/.hidden"), FileHit(path: "/a/Budget.numbers")]
        XCTAssertEqual(FileRanking.inFolder(e, rest: "").map(\.name), ["Budget.numbers", "Old travel.txt", "trains.txt", "Travel"])
        XCTAssertEqual(FileRanking.inFolder(e, rest: "tra").map(\.name), ["trains.txt", "Travel", "Old travel.txt"])
        // Hidden things show only when a "." is typed first.
        XCTAssertEqual(FileRanking.inFolder(e, rest: ".").first?.name, ".hidden")
    }

    func testCollection() {
        var c = FileCollection()
        XCTAssertTrue(c.toggle("/a/one.pdf"))
        XCTAssertTrue(c.toggle("/a/two.pdf"))
        XCTAssertEqual(c.summary, "2 collected: one.pdf, two.pdf")
        XCTAssertFalse(c.toggle("/a/one.pdf"))      // again = taken out
        XCTAssertEqual(c.paths, ["/a/two.pdf"])
        XCTAssertEqual(FileCollection.Action.open.title(1), "Open it")
        XCTAssertEqual(FileCollection.Action.copyFiles.title(3), "Copy the 3 files")
        c.empty()
        XCTAssertTrue(c.isEmpty)
    }

    func testAnAppsLastFilesAreReadFromTheMacsList() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let a = dir.appendingPathComponent("first.txt"), b = dir.appendingPathComponent("gone.txt")
        try Data("a".utf8).write(to: a); try Data("b".utf8).write(to: b)
        let items = try [a, b].map { ["Bookmark": try $0.bookmarkData(), "uuid": UUID().uuidString] as NSDictionary }
        let list = try NSKeyedArchiver.archivedData(withRootObject: ["items": items, "properties": [:]] as NSDictionary, requiringSecureCoding: false)
        try FileManager.default.removeItem(at: b)
        XCTAssertEqual(RecentFiles.paths(inList: list).map { ($0 as NSString).lastPathComponent }, ["first.txt"])
        XCTAssertEqual(RecentFiles.paths(inList: Data("not a list".utf8)), [])
        XCTAssertEqual(RecentFiles.listNames(bundleID: "com.Example.App").first, "com.example.app.sfl4")
    }
}
