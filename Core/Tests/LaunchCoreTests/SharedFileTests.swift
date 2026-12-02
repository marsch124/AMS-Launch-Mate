import XCTest
@testable import LaunchCore

final class SharedFileTests: XCTestCase {
    private var folder: URL!
    private var shared: SharedFile { SharedFile(folder: folder) }

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("shared-" + UUID().uuidString)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private func library(_ names: String..., at: Double = 1_800_000_000) -> Library {
        var lib = Library.starter()
        lib.snippets = names.map { Snippet(id: $0, groupID: "my-snippets", name: $0, keyword: $0, text: "text of " + $0,
                                           changedAt: Date(timeIntervalSince1970: at)) }
        return lib
    }

    func testAMacWithNothingNeverWritesAFile() {
        XCTAssertEqual(shared.write(Library.starter()), .nothingToShare)
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.url.path))
    }

    func testFirstMacWritesSecondMacGetsItAndBothAreJoined() throws {
        guard case .written = shared.write(library("one")) else { return XCTFail("not written") }
        // The second Mac has a thing of its own: both are in the file and on the Mac afterwards.
        guard case .written(let joined) = shared.write(library("two")) else { return XCTFail("not joined") }
        XCTAssertEqual(joined.snippets.map(\.id), ["one", "two"])
        guard case .read(let onDisk) = shared.look() else { return XCTFail("not readable") }
        XCTAssertEqual(onDisk, joined)
        // Nothing new: nothing is written again.
        XCTAssertEqual(shared.write(joined), .same(joined))
        // A Mac with nothing of its own takes what is there.
        XCTAssertEqual(shared.write(Library.starter()), .same(joined))
    }

    func testTheNewerChangeWins() {
        _ = shared.write(library("one", at: 1_800_000_000))
        var newer = library("one", at: 1_800_000_500)
        newer.snippets[0].text = "changed on the other Mac"
        guard case .written(let joined) = shared.write(newer) else { return XCTFail("not written") }
        XCTAssertEqual(joined.snippets[0].text, "changed on the other Mac")
        // The Mac that still holds the older text gets the newer one and writes nothing.
        guard case .same(let got) = shared.write(library("one", at: 1_800_000_000)) else { return XCTFail("wrote") }
        XCTAssertEqual(got.snippets[0].text, "changed on the other Mac")
    }

    func testAnUnreadableFileIsNeverWrittenOver() throws {
        let junk = Data("{ not a library".utf8)
        try junk.write(to: shared.url)
        XCTAssertEqual(shared.look(), .damaged(junk))
        XCTAssertEqual(shared.write(library("one")), .damaged)
        XCTAssertEqual(try Data(contentsOf: shared.url), junk)
        // Only when the user says so — and the unreadable file is kept first.
        let park = folder.appendingPathComponent("Safety copies")
        guard case .written = shared.write(library("one"), overDamaged: true, park: park) else { return XCTFail("not written") }
        let kept = try FileManager.default.contentsOfDirectory(atPath: park.path)
        XCTAssertEqual(kept.count, 1)
        XCTAssertEqual(try Data(contentsOf: park.appendingPathComponent(kept[0])), junk)
    }

    func testAFileWithoutGroupsCountsAsDamaged() throws {
        try Data(#"{"format":2,"groups":[],"snippets":[]}"#.utf8).write(to: shared.url)
        XCTAssertEqual(shared.write(library("one")), .damaged)
    }

    func testAFileFromANewerVersionIsLeftAlone() throws {
        let future = Data(#"{"format":99,"groups":[{"id":"g","name":"G"}],"somethingNew":true}"#.utf8)
        try future.write(to: shared.url)
        XCTAssertEqual(shared.look(), .newer)
        XCTAssertEqual(shared.write(library("one")), .newer)
        XCTAssertEqual(try Data(contentsOf: shared.url), future)
    }

    func testAFileIcloudHasNotBroughtYetIsWaitedFor() throws {
        // iCloud's stand-in: the file is known, its content is not on this Mac.
        try Data().write(to: shared.standIn)
        XCTAssertEqual(shared.look(), .waiting)
        XCTAssertEqual(shared.write(library("one")), .waiting)
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.url.path))
    }

    func testAnEmptyFileCountsAsNoFile() throws {
        try Data().write(to: shared.url)
        XCTAssertEqual(shared.look(), .absent)
        guard case .written = shared.write(library("one")) else { return XCTFail("not written") }
    }
}
