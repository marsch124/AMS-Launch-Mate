import XCTest
@testable import LaunchCore

final class ExtrasTests: XCTestCase {
    func testWebAddress() {
        XCTAssertEqual(WebAddress.url(from: "example.com"), "https://example.com")
        XCTAssertEqual(WebAddress.url(from: "www.x.se/page?a=1"), "https://www.x.se/page?a=1")
        XCTAssertEqual(WebAddress.url(from: "http://localhost:8080"), "http://localhost:8080")
        XCTAssertNil(WebAddress.url(from: "3.5"))
        XCTAssertNil(WebAddress.url(from: "notes.txt"))
        XCTAssertNil(WebAddress.url(from: "safari"))
        XCTAssertNil(WebAddress.url(from: "g cats.com"))
    }

    func testWebSearch() {
        let hit = Searches.match("g red cats", in: WebSearch.starters)
        XCTAssertEqual(hit?.search.name, "Google")
        XCTAssertEqual(hit?.words, "red cats")
        XCTAssertEqual(hit?.search.url(for: "red & cats"), "https://www.google.com/search?q=red%20%26%20cats")
        XCTAssertEqual(Searches.match("yt", in: WebSearch.starters)?.words, "")
        XCTAssertNil(Searches.match("safari", in: WebSearch.starters))
        var removed = WebSearch.starters
        removed[0].removedAt = Date()
        XCTAssertNil(Searches.match("g cats", in: removed))
    }

    func testOldFileGetsReadyMadeSearches() throws {
        let old = #"{"format":1,"groups":[],"snippets":[],"links":[],"shortNames":[],"offApps":[]}"#
        XCTAssertEqual(try Library.decode(Data(old.utf8)).searches.count, 5)
    }

    func testActionsFoundByTheirOwnWords() {
        let lines = MacAction.all(cleanShot: true).map(\.candidate)
        XCTAssertEqual(Ranking.results(typed: "dark mode", candidates: lines, uses: Uses()).first?.title, "Switch day and night look")
        XCTAssertEqual(Ranking.results(typed: "bluetooth", candidates: lines, uses: Uses()).first?.title, "Bluetooth")
        XCTAssertEqual(Ranking.results(typed: "ocr", candidates: lines, uses: Uses()).first?.title, "CleanShot: Read text from the screen")
        XCTAssertFalse(MacAction.all(cleanShot: false).contains { $0.id.hasPrefix("cleanshot.") })
        XCTAssertEqual(Ranking.results(typed: "fan", candidates: lines, uses: Uses()).first?.title, "Fans full speed for 1 minute")
        XCTAssertEqual(MacAction.fanFull.does, .fanFull(seconds: 60))
        XCTAssertEqual(MacAction.fanFull10.does, .fanFull(seconds: 600))
    }

    func testIPadScreenFoundByIpadext() {
        let lines = MacAction.all(cleanShot: false).map(\.candidate)
        XCTAssertEqual(Ranking.results(typed: "ipadext", candidates: lines, uses: Uses()).first?.title, "iPad as extended screen")
        XCTAssertEqual(Ranking.results(typed: "ipadoff", candidates: lines, uses: Uses()).first?.title, "iPad screen off")
        XCTAssertEqual(MacAction.iPadExtend.does, .iPadScreen(on: true))
        XCTAssertEqual(MacAction.iPadOff.does, .iPadScreen(on: false))
    }

    func testHandOverLinesKeepTheirOrder() {
        let lines = MacAction.all(cleanShot: false).map(\.candidate)
        let order = ["Capture area", "Open AMS Hand Over Mac", "Capture window", "Capture full screen", "Text capture", "Repeat last area"]
        for cleanShot in [false, true] {
            let all = MacAction.all(cleanShot: cleanShot).map(\.candidate)
            for word in ["capture", "screenshot", "hand over", "handover", "quick mark"] {
                let titles = Ranking.results(typed: word, candidates: all, uses: Uses()).map(\.title).filter(order.contains)
                XCTAssertEqual(titles, order, word)
            }
        }
        // "mark" / "area" are no trigger words: they may only show lower (word inside a title), never above an app that starts with them.
        for word in ["mark", "area"] {
            let app = Candidate(id: "app:\(word)", kind: .app, title: word.capitalized + " Pad")
            let titles = Ranking.results(typed: word, candidates: [app] + lines, uses: Uses()).map(\.title)
            XCTAssertEqual(titles.first, word.capitalized + " Pad", word)
        }
        XCTAssertEqual(MacAction.handOverCapture.does, .handOverCapture(link: "amshandover://capture/area"))
        XCTAssertEqual(MacAction.handOverOpen.does, .handOverOpen)
    }

    func testBatteries() {
        XCTAssertTrue(Batteries.asked("bat"))
        XCTAssertFalse(Batteries.asked("ba"))
        XCTAssertEqual(Batteries.mac(pmset: " -InternalBattery-0 (id=1)\t95%; AC attached; not charging present: true")?.level, "95 %")
        let ioreg = """
        +-o AppleDeviceManagementHIDEventService  <class …>
            {
              "Product" = "Magic Keyboard"
              "BatteryPercent" = 82
            }
        +-o AppleDeviceManagementHIDEventService  <class …>
            {
              "Product" = "Magic Mouse"
              "BatteryPercent" = 45
            }
        """
        XCTAssertEqual(Batteries.hid(ioreg: ioreg), [BatteryLevel(device: "Magic Keyboard", level: "82 %"),
                                                     BatteryLevel(device: "Magic Mouse", level: "45 %")])
        let profiler = """
        Bluetooth:
              Connected:
                  AirPods Pro:
                      Address: 00
                      Case Battery Level: 60 %
                      Left Battery Level: 90 %
                      Right Battery Level: 85 %
                  Speaker:
                      Address: 01
                      Minor Type: Loudspeaker
              Not Connected:
                  Old AirPods:
                      Left Battery Level: 100 %
        """
        XCTAssertEqual(Batteries.bluetooth(profiler: profiler), [BatteryLevel(device: "AirPods Pro", level: "Case 60 % · L 90 % · R 85 %"),
                                                          BatteryLevel(device: "Speaker", level: "", kind: "Loudspeaker")])
        // Merged: Mac first, levels before level-less, one line per device.
        let merged = Batteries.merge([[BatteryLevel(device: "This Mac", level: "80 %")],
                                      [BatteryLevel(device: "Speaker", level: "", kind: "Loudspeaker"),
                                       BatteryLevel(device: "Magic Mouse", level: "45 %")],
                                      [BatteryLevel(device: "magic mouse", level: "", kind: "Mouse")]])
        XCTAssertEqual(merged.map(\.device), ["This Mac", "Magic Mouse", "Speaker"])
        XCTAssertEqual(merged[1].kind, "Mouse")
        XCTAssertEqual(merged[2].title, "Speaker (Loudspeaker) — connected, no level reported")
        XCTAssertEqual(BatteryLevel(device: "AirPods Pro", level: "90 %", kind: "Headphones").title, "AirPods Pro (Headphones) — 90 %")
        XCTAssertTrue(Batteries.asked("batt") && Batteries.asked("blue") && Batteries.asked("dev"))
    }

    func testSpeedResult() {
        let json = #"{"dl_throughput": 245000000, "ul_throughput": 38400000, "responsiveness": 1200}"#
        XCTAssertEqual(SpeedResult.parse(json: Data(json.utf8))?.lines, ["Download 245 Mbit/s", "Upload 38.4 Mbit/s", "Responsiveness: High"])
        XCTAssertNil(SpeedResult.parse(json: Data("{}".utf8)))
    }

    func testHotKeyText() {
        XCTAssertEqual(HotKey.snippetPickerDefault.text(letter: "p"), "⌥⌘P")
        XCTAssertEqual(HotKey(keyCode: 49, modifiers: HotKey.command).text(letter: "Space"), "⌘Space")
        XCTAssertFalse(HotKey(keyCode: 35, modifiers: HotKey.shift).isUsable)
    }

    func testDoubleExpansion() {
        var d = DoubleExpansion()
        d.expanded(at: 10)
        XCTAssertFalse(d.foreignDelete(at: 10.05))
        XCTAssertFalse(d.foreignDelete(at: 10.06))
        XCTAssertTrue(d.foreignDelete(at: 10.07))     // another app took three letters away at once
        d.expanded(at: 20)
        XCTAssertFalse(d.foreignDelete(at: 20.1))
        XCTAssertFalse(d.foreignDelete(at: 20.5))     // a hand, slowly
        XCTAssertFalse(d.foreignDelete(at: 20.9))     // too late anyway
        d.expanded(at: 30)
        d.typed()
        XCTAssertFalse(d.foreignDelete(at: 30.01))
    }
}

final class TimerAskTests: XCTestCase {
    func testTimer() {
        XCTAssertEqual(TimerAsk.seconds(from: "Timer 3"), 180)
        XCTAssertEqual(TimerAsk.seconds(from: "timer 1.5"), 90)
        XCTAssertEqual(TimerAsk.seconds(from: "timer 45s"), 45)
        XCTAssertEqual(TimerAsk.seconds(from: "timer 2 h"), 7200)
        XCTAssertEqual(TimerAsk.seconds(from: "timer 10 min"), 600)
        XCTAssertNil(TimerAsk.seconds(from: "timer"))
        XCTAssertNil(TimerAsk.seconds(from: "timer 0"))
        XCTAssertNil(TimerAsk.seconds(from: "timer 99h"))
        XCTAssertEqual(TimerAsk.seconds(from: "3 min"), 180)   // 0.19: a time alone starts a timer
        XCTAssertEqual(TimerAsk.words(90), "1 minute 30 seconds")
        XCTAssertEqual(TimerAsk.words(180), "3 minutes")
        XCTAssertTrue(TimerAsk.asked("tim"))
        XCTAssertFalse(TimerAsk.asked("ti"))
    }

    func testHealthRule() {
        let now = 1_000_000.0
        XCTAssertFalse(HealthRule.shouldWarn(restarts: [now - 10, now - 20, now - 30], now: now))     // 3 = still fine
        XCTAssertTrue(HealthRule.shouldWarn(restarts: [now - 10, now - 20, now - 30, now - 40], now: now))
        XCTAssertFalse(HealthRule.shouldWarn(restarts: [now - 90_000, now - 91_000, now - 92_000, now - 93_000], now: now)) // older than a day
        let log = (1...450).map { "line \($0)" }.joined(separator: "\n")
        let cut = HealthRule.trimmed(log)
        XCTAssertEqual(cut.split(separator: "\n").count, 400)
        XCTAssertTrue(cut.hasPrefix("line 51\n"))
        XCTAssertTrue(HealthRule.line("x", at: Date(timeIntervalSince1970: 0), calendar: Calendar(identifier: .gregorian)).hasSuffix("  x"))
    }

    func testOftenPickedLineBeatsBetterNameMatch() {
        let a = Candidate(id: "app:/a", kind: .app, title: "Mail")
        let b = Candidate(id: "app:/b", kind: .app, title: "Mail Companion Extra Long Name")
        var uses = Uses()
        for _ in 0..<12 { uses.note("app:/b") }
        XCTAssertEqual(Ranking.results(typed: "mail", candidates: [a, b], uses: uses).first?.title, "Mail Companion Extra Long Name")
    }

    func testPickAfterTypedWordGoesFirstForThatWord() {
        let a = Candidate(id: "app:/a", kind: .app, title: "Mail")
        let b = Candidate(id: "app:/b", kind: .app, title: "Maps")
        var uses = Uses()
        for _ in 0..<4 { uses.note("app:/b", typed: "m") }
        XCTAssertEqual(Ranking.results(typed: "m", candidates: [a, b], uses: uses).first?.title, "Maps")
        // never typed "ma": falls back to what was picked after "m"
        XCTAssertEqual(Ranking.results(typed: "ma", candidates: [a, b], uses: uses).first?.title, "Maps")
        // another word has its own habits
        uses.note("app:/a", typed: "mai")
        XCTAssertEqual(Ranking.results(typed: "mai", candidates: [a, b], uses: uses).first?.title, "Mail")
        // old file without byWord still reads
        let old = try? JSONDecoder().decode(Uses.self, from: Data(#"{"byKey":{}}"#.utf8))
        XCTAssertEqual(old, Uses())
    }

    // 0.14: network lines.
    func testNetworkLinesParseAndAsk() {
        XCTAssertTrue(NetworkInfo.asked("ip")); XCTAssertTrue(NetworkInfo.asked("pin")); XCTAssertTrue(NetworkInfo.asked("wifi"))
        XCTAssertFalse(NetworkInfo.asked("ipad")); XCTAssertFalse(NetworkInfo.asked("pi"))
        let profiler = """
        Wi-Fi:
              Interfaces:
                en0:
                  Status: Connected
                  Current Network Information:
                    <redacted>:
                      PHY Mode: 802.11n
                      Channel: 3 (2GHz, 20MHz)
                      Signal / Noise: -39 dBm / -95 dBm
                      Transmit Rate: 72
                  Other Local Wi-Fi Networks:
                    <redacted>:
                      Signal / Noise: -80 dBm / -95 dBm
        """
        XCTAssertEqual(NetworkInfo.wifi(profiler: profiler), ["Wi-Fi signal: Excellent (-39 dBm)", "Wi-Fi: 802.11n · channel 3 (2GHz · 20MHz) · 72 Mbit/s"])
        XCTAssertEqual(NetworkInfo.wifi(profiler: "Wi-Fi:\n Status: Off"), ["Wi-Fi: not connected"])
        let p = NetworkInfo.ping(output: "3 packets transmitted, 3 packets received, 0.0% packet loss\nround-trip min/avg/max/stddev = 60.485/93.078/119.916/24.601 ms")
        XCTAssertEqual(p.ms, 93); XCTAssertEqual(p.received, 3); XCTAssertEqual(p.sent, 3)
        XCTAssertNil(NetworkInfo.ping(output: "3 packets transmitted, 0 packets received, 100.0% packet loss").ms)
        XCTAssertEqual(NetworkInfo.cleanAddress("62.87.103.165\n"), "62.87.103.165")
        XCTAssertEqual(NetworkInfo.cleanAddress("<html>error</html>"), "")
    }

    // 0.15: live numbers for the Speed window.
    func testLiveSpeedNumbers() {
        XCTAssertEqual(LiveSpeed.mbit(from: 0, to: 1_250_000, seconds: 1), 10, accuracy: 0.001)
        XCTAssertEqual(LiveSpeed.mbit(from: UInt32.max - 99, to: 100, seconds: 1), 0.0016, accuracy: 0.0001)
        XCTAssertEqual(LiveSpeed.pingTime("64 bytes from 1.1.1.1: icmp_seq=0 ttl=57 time=93.1 ms"), 93.1)
        XCTAssertNil(LiveSpeed.pingTime("Request timeout for icmp_seq 0"))
        XCTAssertEqual(LiveSpeed.trimmed([Double?](repeating: 1, count: 80)).count, 60)
    }

    // 0.16: plain-words verdicts, router, DNS, trace, history.
    func testVerdictsAndExtras() {
        XCTAssertEqual(SpeedVerdict.ping(400).level, .bad)
        XCTAssertEqual(SpeedVerdict.ping(20).level, .veryGood)
        XCTAssertEqual(SpeedVerdict.download(245).level, .veryGood)
        XCTAssertEqual(SpeedVerdict.upload(3).level, .soso)
        XCTAssertEqual(SpeedVerdict.signal(-41).level, .veryGood)
        XCTAssertEqual(SpeedVerdict.signal(-80).level, .bad)
        XCTAssertEqual(SpeedVerdict.overall([("ping", .bad), ("signal", .good)]), "In short: there is a problem: ping.")
        XCTAssertEqual(SpeedVerdict.overall([("ping", .good), ("signal", .veryGood)]), "In short: the connection looks fine.")
        XCTAssertEqual(NetworkExtras.router(route: "   route to: default\n    gateway: 192.168.188.1\n"), "192.168.188.1")
        XCTAssertEqual(NetworkExtras.dnsServer(scutil: "resolver #1\n  nameserver[0] : 192.168.188.1\n"), "192.168.188.1")
        XCTAssertEqual(NetworkExtras.dnsMs(dig: ";; Query time: 119 msec"), 119)
        let hops = TraceHop.parse("traceroute to 1.1.1.1\n 1  192.168.188.1  3.456 ms\n 2  *\n 3  10.0.0.1  12.5 ms")
        XCTAssertEqual(hops, [TraceHop(number: 1, address: "192.168.188.1", ms: 3.456), TraceHop(number: 2, address: nil, ms: nil),
                              TraceHop(number: 3, address: "10.0.0.1", ms: 12.5)])
        var list: [SpeedRecord] = []
        for i in 0..<12 { list = SpeedHistory.adding(SpeedRecord(at: Date(timeIntervalSince1970: Double(i)), downMbit: Double(i), upMbit: 1), to: list) }
        XCTAssertEqual(list.count, 10); XCTAssertEqual(list.first?.downMbit, 11)
    }

    func testSpeedLogKeepsAllAndWritesCSV() throws {
        var log: [SpeedLogEntry] = []
        for i in 0..<25 { log = SpeedLog.adding(SpeedLogEntry(at: Date(timeIntervalSince1970: Double(i) * 60), downMbit: Double(i), upMbit: 1), to: log) }
        XCTAssertEqual(log.count, 25)
        XCTAssertEqual(SpeedLog.migrated(from: [SpeedRecord(at: Date(), downMbit: 5, upMbit: 2)]).first?.downMbit, 5)
        XCTAssertEqual(SpeedLog.connection(router: "192.168.188.1", modemAddress: "192.168.188.1"), "Mobile modem (SIM card)")
        XCTAssertEqual(SpeedLog.connection(router: "10.0.0.1", modemAddress: "192.168.188.1"), "Wi-Fi or other network")
        let e = SpeedLogEntry(at: Date(timeIntervalSince1970: 0), downMbit: 12.34, upMbit: 3, pingMs: 20, wifi: ["a", "b"], comment: "In the \"kitchen\", slow")
        let csv = SpeedLog.csv([e], timeZone: TimeZone(identifier: "UTC")!)
        XCTAssertTrue(csv.contains("1970-01-01,00:00:00,12.3,3.0,,20,"))
        XCTAssertTrue(csv.contains("a | b"))
        XCTAssertTrue(csv.contains("\"In the \"\"kitchen\"\", slow\""))
        let a = SpeedLogEntry(id: "a", at: Date(timeIntervalSince1970: 1), downMbit: 1, upMbit: 1, router: "10.0.0.1")
        let b = SpeedLogEntry(id: "b", at: Date(timeIntervalSince1970: 2), downMbit: 1, upMbit: 1, router: "10.0.0.1")
        let c = SpeedLogEntry(id: "c", at: Date(timeIntervalSince1970: 3), downMbit: 1, upMbit: 1, router: "10.9.9.9")
        let r = SpeedLog.setPlace(" Hotel ", for: "b", in: [a, b, c], map: [:])
        XCTAssertEqual(r.log.map(\.place), ["Hotel", "Hotel", ""]); XCTAssertEqual(r.map, ["10.0.0.1": "Hotel"])
        // An older file without the new fields still reads.
        let old = #"{"at":0,"downMbit":1,"upMbit":2}"#.data(using: .utf8)!
        XCTAssertEqual(try JSONDecoder().decode(SpeedLogEntry.self, from: old).comment, "")
    }
}
