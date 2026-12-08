import XCTest
@testable import LaunchCore

final class Commands2Tests: XCTestCase {
    func testTodoForParagon() {
        XCTAssertEqual(ParagonCapture.parse("todo buy milk"), .add("buy milk"))
        XCTAssertEqual(ParagonCapture.parse("Task  buy milk "), .add("buy milk"))
        XCTAssertEqual(ParagonCapture.parse("td call Anna"), .add("call Anna"))
        XCTAssertEqual(ParagonCapture.parse("todo"), .hint)
        XCTAssertEqual(ParagonCapture.parse("todo "), .hint)
        XCTAssertEqual(ParagonCapture.parse("td"), .none)
        XCTAssertEqual(ParagonCapture.parse("todos buy"), .none)
        XCTAssertEqual(ParagonCapture.link(for: "buy milk & eggs"), "amspara://capture?text=buy%20milk%20%26%20eggs")
        XCTAssertEqual(ParagonCapture.link(for: "Åre 100%"), "amspara://capture?text=%C3%85re%20100%25")
    }

    func testTimerWithoutTheWord() {
        XCTAssertEqual(TimerAsk.seconds(from: "10m"), 600)
        XCTAssertEqual(TimerAsk.seconds(from: "30s"), 30)
        XCTAssertEqual(TimerAsk.seconds(from: "2h"), 7200)
        XCTAssertEqual(TimerAsk.seconds(from: "1.5h"), 5400)
        XCTAssertEqual(TimerAsk.seconds(from: "90 sec"), 90)
        XCTAssertEqual(TimerAsk.seconds(from: "10 min"), 600)
        XCTAssertEqual(TimerAsk.seconds(from: "timer 2 hours"), 7200)
        XCTAssertNil(TimerAsk.seconds(from: "10"))
        XCTAssertNil(TimerAsk.seconds(from: "5 m in ft"))
        XCTAssertNil(TimerAsk.seconds(from: "10 min in s"))
        XCTAssertNil(TimerAsk.seconds(from: "2h+3"))
        XCTAssertNil(TimerAsk.seconds(from: "safari"))
        XCTAssertNil(TimerAsk.seconds(from: "0m"))
    }

    func testTimersKeptOverAQuit() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let saved = [SavedTimer(id: "run", end: now.addingTimeInterval(60), length: 120),
                     SavedTimer(id: "ended", end: now.addingTimeInterval(-3600), length: 300),
                     SavedTimer(id: "old", end: now.addingTimeInterval(-13 * 3600), length: 300)]
        let r = TimerKeeping.restore(saved, now: now)
        XCTAssertEqual(r.running.map(\.id), ["run"])
        XCTAssertEqual(r.ended.map(\.id), ["ended"])
        XCTAssertEqual(r.dropped.map(\.id), ["old"])
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertEqual(TimerKeeping.endedLine(Date(timeIntervalSince1970: 14 * 3600 + 5 * 60), timeZone: utc),
                       "It ended at 14:05, while AMS Launch Mate was closed.")
    }

    func testQuitMatching() {
        let apps = [RunningApp(bundleID: "a", name: "Mail"), RunningApp(bundleID: "b", name: "Safari"),
                    RunningApp(bundleID: "me", name: "AMS Launch Mate"), RunningApp(bundleID: "c", name: "Super Safe Notes")]
        let skip: Set<String> = ["me"]
        XCTAssertEqual(QuitAsk.match("quit", running: apps, exclude: skip)?.map(\.bundleID), ["a", "b", "c"])
        XCTAssertEqual(QuitAsk.match("quit saf", running: apps, exclude: skip)?.map(\.bundleID), ["b", "c"])
        XCTAssertEqual(QuitAsk.match("Quit launch", running: apps, exclude: skip)?.map(\.bundleID), [])
        XCTAssertNil(QuitAsk.match("quite", running: apps, exclude: skip))
        XCTAssertNil(QuitAsk.match("safari", running: apps, exclude: skip))
    }

    func testBluetoothLines() {
        let d = [BluetoothDevice(address: "1", name: "AirPods Pro", connected: false),
                 BluetoothDevice(address: "2", name: "Magic Keyboard", connected: true)]
        XCTAssertEqual(BluetoothAsk.lines("connect air", devices: d).map(\.title), ["Connect AirPods Pro"])
        XCTAssertEqual(BluetoothAsk.lines("connect", devices: d).map(\.title), ["Connect AirPods Pro", "Disconnect Magic Keyboard"])
        XCTAssertEqual(BluetoothAsk.lines("disconnect", devices: d).map(\.title), ["Disconnect Magic Keyboard", "Connect AirPods Pro"])
        XCTAssertEqual(BluetoothAsk.lines("disconnect key", devices: d).map(\.title), ["Disconnect Magic Keyboard"])
        XCTAssertTrue(BluetoothAsk.lines("conn", devices: d).isEmpty == false)
        XCTAssertTrue(BluetoothAsk.lines("con", devices: d).isEmpty)
        XCTAssertTrue(BluetoothAsk.lines("safari", devices: d).isEmpty)
    }

    func testDiskEjectRule() {
        func v(_ n: String, _ p: String, i: Bool, e: Bool, r: Bool = false) -> DiskVolume { DiskVolume(name: n, path: p, isInternal: i, isEjectable: e, isRemovable: r) }
        XCTAssertTrue(DiskEject.shouldEject(v("Stick", "/Volumes/Stick", i: false, e: true)))
        XCTAssertTrue(DiskEject.shouldEject(v("Installer", "/Volumes/Installer", i: true, e: true)))   // a disk image
        XCTAssertFalse(DiskEject.shouldEject(v("Macintosh HD", "/", i: true, e: false)))
        XCTAssertFalse(DiskEject.shouldEject(v("Data", "/System/Volumes/Data", i: true, e: false)))
        XCTAssertFalse(DiskEject.shouldEject(v("Internal", "/Volumes/Internal", i: true, e: false)))
        XCTAssertFalse(DiskEject.shouldEject(v("com.apple.TimeMachine.localsnapshots", "/Volumes/com.apple.TimeMachine.localsnapshots", i: false, e: false)))
        XCTAssertEqual(DiskEject.message(ejected: 2, failed: []).text, "Ejected 2 disks")
        XCTAssertEqual(DiskEject.message(ejected: 1, failed: []).text, "Ejected 1 disk")
        XCTAssertEqual(DiskEject.message(ejected: 0, failed: []).text, "No disks to eject")
        let bad = DiskEject.message(ejected: 1, failed: ["Stick"])
        XCTAssertEqual(bad.text, "Could not eject Stick — it is in use")
        XCTAssertFalse(bad.ok)
    }
}
