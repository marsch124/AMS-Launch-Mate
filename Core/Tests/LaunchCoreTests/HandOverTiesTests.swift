import XCTest
@testable import LaunchCore

final class HandOverTiesTests: XCTestCase {
    func testHandOverVersionCompare() {
        XCTAssertFalse(HandOverStatus.version("0.9", atLeast: "0.20"))
        XCTAssertTrue(HandOverStatus.version("0.20", atLeast: "0.20"))
        XCTAssertTrue(HandOverStatus.version("0.20.1", atLeast: "0.20"))
        XCTAssertTrue(HandOverStatus.version("1.0", atLeast: "0.20"))
        XCTAssertEqual(HandOverStatus.of(installedVersion: "0.19", installed: true), .old)
        XCTAssertEqual(HandOverStatus.of(installedVersion: nil, installed: false), .notInstalled)
        XCTAssertEqual(HandOverStatus.warning(.old, capture: false), nil)
        XCTAssertEqual(SendToPhone.line(files: 2, folders: 1)?.title, "Send all 2 to the iPhone")
        XCTAssertNil(SendToPhone.line(files: 0, folders: 2))
    }

    func testReceivedLinesOrder() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let files = [ReceivedFile(path: "/h/a.png", date: now.addingTimeInterval(-500)),
                     ReceivedFile(path: "/h/b.pdf", date: now),
                     ReceivedFile(path: "/h/c.txt", date: now.addingTimeInterval(-90_000))]
        XCTAssertEqual(ReceivedFiles.newest(files, limit: 2).map(\.path), ["/h/b.pdf", "/h/a.png"])
        XCTAssertTrue(ReceivedAsk.asked("rec"))
        XCTAssertTrue(ReceivedAsk.asked("From iPhone"))
        XCTAssertFalse(ReceivedAsk.asked("re"))
        let received = [Candidate(id: "file:/h/b.pdf", kind: .file, title: "b.pdf")]
        let ranked = [Candidate(id: "app:/Recorder.app", kind: .app, title: "Recorder"),
                      Candidate(id: "app:/Screen Recording.app", kind: .app, title: "Screen Recording")]
        let short = ReceivedAsk.merge(typed: "rec", ranked: ranked, received: received, uses: Uses(), now: now).map(\.title)
        XCTAssertEqual(short, ["Recorder", "b.pdf", "Screen Recording"])
        let full = ReceivedAsk.merge(typed: "received", ranked: ranked, received: received, uses: Uses(), now: now).map(\.title)
        XCTAssertEqual(full.first, "b.pdf")
    }

    func testWhatCountsAsReceived() {
        XCTAssertTrue(ReceivedFiles.counts(name: "photo.jpg", isFolder: false))
        XCTAssertFalse(ReceivedFiles.counts(name: ".DS_Store", isFolder: false))
        XCTAssertFalse(ReceivedFiles.counts(name: "2026-12-08", isFolder: true))
    }

    func testCaptureLinksStayBehind() {
        XCTAssertTrue(QuietLink.staysBehind("amshandover://capture/area"))
        XCTAssertTrue(QuietLink.staysBehind(" AMSHandOver://capture/window "))
        XCTAssertFalse(QuietLink.staysBehind("amshandover://open"))
        XCTAssertFalse(QuietLink.staysBehind("cleanshot://capture-area"))
        XCTAssertFalse(QuietLink.staysBehind("https://capture.example.com"))
    }

    /// 0.21: the screenshot history — which words ask for it, which files count, the link for ⌘↩.
    func testShotHistory() {
        XCTAssertTrue(ShotAsk.asked("hist"))
        XCTAssertTrue(ShotAsk.asked("History"))
        XCTAssertTrue(ShotAsk.asked("screenshots"))
        XCTAssertFalse(ShotAsk.asked("hi"))
        XCTAssertFalse(ShotAsk.asked("histogram"))
        XCTAssertTrue(ShotAsk.isFull("history"))
        XCTAssertFalse(ShotAsk.isFull("hist"))
        XCTAssertTrue(ShotAsk.isShot("/Users/a/Pictures/Hand Over history/Screenshot 2026-12-09 at 07.12.33.png"))
        XCTAssertFalse(ShotAsk.isShot("/Users/a/Downloads/Hand Over history/x.png"))
        XCTAssertFalse(ShotAsk.counts(name: ".sessions.json"))
        XCTAssertTrue(ShotAsk.counts(name: "Screenshot 2026-12-09 at 07.12.33.png"))
        XCTAssertEqual(ShotAsk.link(forFile: "Screenshot 2026-12-09 at 07.12.33.png")?.absoluteString,
                       "amshandover://history/Screenshot%202026-12-09%20at%2007.12.33.png")
        let shot = Candidate(id: "file:/s.png", kind: .file, title: "Screenshot")
        let app = Candidate(id: "app:/x", kind: .app, title: "Safari")
        XCTAssertEqual(ShotAsk.merge(typed: "history", ranked: [app], shots: [shot], uses: Uses()).map(\.id), ["file:/s.png", "app:/x"])
    }
}
