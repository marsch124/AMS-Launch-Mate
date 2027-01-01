import SwiftUI
import AppKit
import CoreWLAN
import Darwin
import LaunchCore

/// 0.15: the Speed window. The numbers of the speed test and of the network, and four live graphs
/// (ping, Wi-Fi signal, download, upload) of the last 60 seconds. It reads only while the window is open.
@MainActor
final class SpeedMonitor: ObservableObject {
    @Published var ping: [Double?] = []
    @Published var signal: [Double?] = []
    @Published var down: [Double?] = []
    @Published var up: [Double?] = []
    @Published var wifiRate: Double?
    @Published var dns: [Double?] = []
    @Published var trace: [TraceHop]?
    @Published var tracing = false
    /// Seconds since the window opened (one per tick), and where a test began (true) or ended (false).
    @Published var tickCount = 0
    @Published var marks: [(tick: Int, start: Bool)] = []
    func mark(start: Bool) { marks = (marks + [(tickCount, start)]).filter { tickCount - $0.tick <= 60 } }
    private var resolving = false
    private var timer: Timer?
    private var last: (down: UInt32, up: UInt32, at: Date)?
    private var pinging = false

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        tick()
    }

    /// The middle of the last few answers (one slow answer does not decide).
    static func middle(_ samples: [Double?], last n: Int = 8) -> Double? {
        let v = samples.suffix(n).compactMap { $0 }.sorted()
        return v.isEmpty ? nil : v[v.count / 2]
    }

    func stop() { timer?.invalidate(); timer = nil; last = nil }

    private func tick() {
        tickCount += 1
        // Wi-Fi signal: CoreWLAN gives it without any permission (0 = not connected).
        if let w = CWWiFiClient.shared().interface() {
            let rssi = w.rssiValue()
            signal = LiveSpeed.trimmed(signal + [rssi == 0 ? nil : Double(rssi)])
            wifiRate = w.transmitRate() > 0 ? w.transmitRate() : nil
        }
        // Traffic: the Mac's byte counters, once a second.
        let now = Date()
        let c = Self.counters()
        if let last {
            let secs = now.timeIntervalSince(last.at)
            down = LiveSpeed.trimmed(down + [LiveSpeed.mbit(from: last.down, to: c.down, seconds: secs)])
            up = LiveSpeed.trimmed(up + [LiveSpeed.mbit(from: last.up, to: c.up, seconds: secs)])
        }
        last = (c.down, c.up, now)
        // DNS answer time: a made-up name, so the answer is never kept from before.
        if !resolving {
            resolving = true
            Task.detached {
                let text = Shell.run("/usr/bin/dig", ["+tries=1", "+time=2", "x\(Int.random(in: 100000...999999)).apple.com"], seconds: 4)
                let ms = NetworkExtras.dnsMs(dig: text)
                await MainActor.run { self.dns = LiveSpeed.trimmed(self.dns + [ms]); self.resolving = false }
            }
        }
        // Ping: one at a time, so slow answers never pile up.
        if !pinging {
            pinging = true
            Task.detached {
                let text = Shell.run("/sbin/ping", ["-c", "1", "-t", "2", "1.1.1.1"], seconds: 4)
                let ms = LiveSpeed.pingTime(text)
                await MainActor.run { self.ping = LiveSpeed.trimmed(self.ping + [ms]); self.pinging = false }
            }
        }
    }

    /// The way to the internet, hop by hop (about 10 seconds).
    func runTrace() {
        guard !tracing else { return }
        tracing = true
        trace = nil
        Task.detached {
            let text = Shell.run("/usr/sbin/traceroute", ["-n", "-m", "12", "-w", "1", "-q", "1", "1.1.1.1"], seconds: 25)
            let hops = TraceHop.parse(text)
            await MainActor.run { self.trace = hops; self.tracing = false }
        }
    }

    /// Bytes in and out on the Mac's network ports (en0, en1 …).
    private static func counters() -> (down: UInt32, up: UInt32) {
        var list: UnsafeMutablePointer<ifaddrs>?
        var din: UInt32 = 0, dout: UInt32 = 0
        guard getifaddrs(&list) == 0, let first = list else { return (0, 0) }
        defer { freeifaddrs(list) }
        var p: UnsafeMutablePointer<ifaddrs>? = first
        while let a = p {
            let name = String(cString: a.pointee.ifa_name)
            if name.hasPrefix("en"), a.pointee.ifa_addr?.pointee.sa_family == UInt8(AF_LINK), let data = a.pointee.ifa_data {
                let d = data.assumingMemoryBound(to: if_data.self).pointee
                din &+= d.ifi_ibytes; dout &+= d.ifi_obytes
            }
            p = a.pointee.ifa_next
        }
        return (din, dout)
    }
}

struct SpeedView: View {
    @ObservedObject var model: AppModel
    @StateObject private var monitor = SpeedMonitor()
    var runTest: () -> Void
    var close: () -> Void
    @State private var testStart: Date?
    @State private var commenting: SpeedLogEntry?
    @State private var confirmRemove = false
    private let blue = Palette.colour(for: .answer)

    /// What each measurement means, in plain words.
    private var meanings: [(name: String, value: String, verdict: Verdict?, note: String?)] {
        var rows: [(String, String, Verdict?, String?)] = []
        if model.speedRunning {
            rows.append(("Ping", "…", nil, "Wait for the test to end. A busy line always answers slower."))
        } else if let ms = SpeedMonitor.middle(monitor.ping) {
            rows.append(("Ping", "\(Int(ms.rounded())) ms", SpeedVerdict.ping(ms), nil))
        }
        if let s = model.speed {
            rows.append(("Download", String(format: "%.1f Mbit/s", s.result.downMbit), SpeedVerdict.download(s.result.downMbit), nil))
            rows.append(("Upload", String(format: "%.1f Mbit/s", s.result.upMbit), SpeedVerdict.upload(s.result.upMbit), nil))
        }
        if let dbm = monitor.signal.last ?? nil {
            rows.append(("Wi-Fi signal", "\(Int(dbm)) dBm", SpeedVerdict.signal(Int(dbm)), nil))
        }
        if let d = SpeedMonitor.middle(monitor.dns) {
            rows.append(("Web address lookup", "\(Int(d.rounded())) ms", SpeedVerdict.dns(d), nil))
        }
        return rows
    }

    /// Where a test began or ended, as seconds ago.
    private var graphMarks: [GraphMark] {
        monitor.marks.map { GraphMark(secondsAgo: monitor.tickCount - $0.tick, start: $0.start) }.filter { $0.secondsAgo <= 59 }
    }

    private func mark(_ level: VerdictLevel) -> (symbol: String, colour: Color) {
        switch level {
        case .veryGood, .good: return ("checkmark.circle.fill", Palette.colour(named: "green"))
        case .soso: return ("exclamationmark.triangle.fill", Palette.colour(named: "amber"))
        case .bad: return ("xmark.octagon.fill", Palette.colour(named: "red"))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Internet speed").font(.title3.bold()).foregroundStyle(blue)
                    Spacer()
                    Button("Close", action: close).keyboardShortcut(.cancelAction)
                }
                GroupBox {
                    VStack(alignment: .leading, spacing: 4) {
                        if model.speedRunning {
                            TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                                let secs = Int(ctx.date.timeIntervalSince(testStart ?? ctx.date))
                                VStack(alignment: .leading, spacing: 3) {
                                    Label(secs <= 20 ? "Testing… \(secs) s of about 20 s" : "Testing… \(secs) s (a little longer than usual)", systemImage: "timer").monospacedDigit()
                                    ProgressView(value: min(Double(secs), 20), total: 20).tint(blue)
                                    Text("The graphs show the load.").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        } else if let s = model.speed {
                            ForEach(s.result.lines, id: \.self) { Text($0).font(.body.monospacedDigit()) }
                            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                let ago = max(0, Int(ctx.date.timeIntervalSince(s.at)))
                                let agoText = ago < 60 ? "\(ago) s ago" : ago < 3600 ? "\(ago / 60) min \(ago % 60) s ago" : "\(ago / 3600) h \(ago % 3600 / 60) min ago"
                                Text("Speed test at \(s.at.formatted(date: .omitted, time: .standard)) · \(agoText)")
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        } else {
                            Text("No speed test yet.").foregroundStyle(.secondary)
                        }
                        Button { runTest() } label: {
                            Label("Run speed test", systemImage: "speedometer").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(blue).disabled(model.speedRunning)
                        .accessibilityIdentifier("speedRun")
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("What it means").font(.caption.bold()).foregroundStyle(blue)
                        Text(SpeedVerdict.overall(meanings.compactMap { m in m.verdict.map { (m.name.lowercased(), $0.level) } }))
                            .font(.callout.bold())
                        ForEach(Array(meanings.enumerated()), id: \.offset) { _, m in
                            HStack(alignment: .top, spacing: 6) {
                                if let v = m.verdict {
                                    Image(systemName: mark(v.level).symbol).foregroundStyle(mark(v.level).colour).frame(width: 18)
                                } else {
                                    Image(systemName: "hourglass").foregroundStyle(.secondary).frame(width: 18)
                                }
                                VStack(alignment: .leading, spacing: 0) {
                                    Text("\(m.name): \(m.value)").font(.callout.bold())
                                    if let v = m.verdict {
                                        (Text(v.level.word + ". ").bold().foregroundColor(mark(v.level).colour) + Text(v.words))
                                            .font(.caption).fixedSize(horizontal: false, vertical: true)
                                    } else if let note = m.note {
                                        Text(note).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        Text("Rough guide: ping under 60 ms is good, download over 25 and upload over 5 Mbit/s are good, signal above -67 dBm is good.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox {
                    VStack(alignment: .leading, spacing: 2) {
                        if let n = model.network {
                            ForEach(Array(n.info.lines.enumerated()), id: \.offset) { Text($0.element.title).font(.callout) }
                        } else {
                            Text("Looking at the network…").foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                Graph(title: "Ping", unit: "ms", samples: monitor.ping, colour: Palette.colour(named: "magenta"), floorMax: 50, marks: graphMarks)
                Graph(title: "Wi-Fi signal", unit: "dBm", samples: monitor.signal, colour: Palette.colour(named: "violet"), floorMax: nil, signal: true, marks: graphMarks)
                Graph(title: "Download now", unit: "Mbit/s", samples: monitor.down, colour: blue, floorMax: 10, marks: graphMarks)
                Graph(title: "Upload now", unit: "Mbit/s", samples: monitor.up, colour: Palette.colour(named: "brown"), floorMax: 10, marks: graphMarks)
                Graph(title: "Web address lookup", unit: "ms", samples: monitor.dns, colour: Palette.colour(named: "olive"), floorMax: 50, marks: graphMarks)
                Text("Last 60 seconds, newest on the right. Thin lines every 10 seconds; dotted lines mark where a speed test started and ended; click or drag on a graph for the value at that second. Download and upload count everything this Mac sends and receives.")
                    .font(.caption).foregroundStyle(.secondary)
                GroupBox {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("The way to the internet").font(.caption.bold()).foregroundStyle(blue)
                        Button { monitor.runTrace() } label: {
                            Label(monitor.tracing ? "Tracing… about 10 seconds" : "Trace the way", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(blue).disabled(monitor.tracing)
                        if let hops = monitor.trace {
                            ForEach(hops, id: \.number) { h in
                                Text("\(h.number)   " + (h.address.map { "\($0)   " + (h.ms.map { String(format: "%.0f ms", $0) } ?? "") } ?? "no answer"))
                                    .font(.caption.monospacedDigit())
                            }
                            Text("Each line is one stop on the way. A single \"no answer\" is often normal; a long run of them means the way is broken there.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Earlier speed tests").font(.caption.bold()).foregroundStyle(blue)
                            Spacer()
                            if !model.speedLog.isEmpty {
                                Button("Remove history") { confirmRemove = true }.controlSize(.small)
                            }
                        }
                        if model.speedLog.isEmpty {
                            Text("None yet. Every test is kept on this Mac, with the connection it used.").font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("\(model.speedLog.count) tests kept. The last 10 are shown; click one to add a place and comment.").font(.caption2).foregroundStyle(.secondary)
                        }
                        ForEach(model.speedLog.prefix(10)) { r in
                            let level = min(SpeedVerdict.download(r.downMbit).level, SpeedVerdict.upload(r.upMbit).level)
                            Button { commenting = r } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 6) {
                                        Image(systemName: mark(level).symbol).foregroundStyle(mark(level).colour).frame(width: 16)
                                        Text(r.at.formatted(.iso8601.year().month().day().dateSeparator(.dash)) + " " + r.at.formatted(date: .omitted, time: .shortened)).font(.caption)
                                        if !r.comment.isEmpty { Image(systemName: "text.bubble").font(.caption).foregroundStyle(blue) }
                                        Spacer()
                                        Text(String(format: "↓ %.1f   ↑ %.1f Mbit/s", r.downMbit, r.upMbit)).font(.caption.monospacedDigit())
                                    }
                                    let detail = [r.place, r.connection.hasPrefix("Mobile") ? "SIM modem" + (r.simPlan.isEmpty ? "" : " · \(r.simPlan)") : (r.connection.isEmpty ? "" : "Wi-Fi"),
                                                  r.signalDbm.map { "\($0) dBm" } ?? "", r.comment].filter { !$0.isEmpty }.joined(separator: " · ")
                                    if !detail.isEmpty {
                                        Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(2).padding(.leading, 22)
                                    }
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                        Divider()
                        Button { model.exportSpeedLog() } label: {
                            Label("Export all to iCloud", systemImage: "icloud.and.arrow.up").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(blue).disabled(model.speedLog.isEmpty)
                        .accessibilityIdentifier("speedExport")
                        if let x = model.lastExport {
                            HStack {
                                Text("Exported \(x.count) tests at \(x.at.formatted(date: .omitted, time: .standard)).").font(.caption)
                                Spacer()
                                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([x.url]) }.controlSize(.small)
                            }
                            Text("File: Documents/03 Home/02 IT/01 SW/AMS Launch Mate/\(SpeedLogging.exportName)").font(.caption2).foregroundStyle(.secondary)
                        } else if let p = model.exportProblem {
                            Text(p).font(.caption).foregroundStyle(Palette.colour(named: "red"))
                        } else {
                            Text("One file (a sheet Numbers and Excel open) with every test: speeds, ping, Wi-Fi details, SIM card, router, addresses and your comments.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(12)
        }
        .frame(width: 500, height: 720)
        .onAppear {
            monitor.start()
            if model.speedRunning { testStart = Date(); monitor.mark(start: true) }
            model.network = nil
            model.readNetwork()
        }
        .onDisappear { monitor.stop() }
        .sheet(item: $commenting) { entry in
            CommentSheet(entry: entry, blue: blue, knownPlaces: Array(Set(model.speedLog.map(\.place).filter { !$0.isEmpty })).sorted()) { place, text in model.setNote(place: place, comment: text, for: entry.id); commenting = nil } cancel: { commenting = nil }
        }
        .alert("Remove all \(model.speedLog.count) tests from this Mac?", isPresented: $confirmRemove) {
            Button("Remove", role: .destructive) { model.speedLog = [] }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The file already exported to iCloud stays as it is.") }
        .onChange(of: model.speedRunning) { _, running in testStart = running ? Date() : nil; monitor.mark(start: running) }
    }
}

/// A small line graph: the last 60 seconds, newest on the right; a gap where there was no answer.
/// A test's comment: Cancel (Esc) and Save; Return makes a new line.
private struct CommentSheet: View {
    let entry: SpeedLogEntry
    let blue: Color
    let knownPlaces: [String]
    var save: (String, String) -> Void
    var cancel: () -> Void
    @State private var text = ""
    @State private var place = ""
    /// A list is open: Escape, Enter and ⌘↩ are its own.
    @State private var picking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Place and comment").font(.headline).foregroundStyle(blue)
            Text(entry.at.formatted(.iso8601.year().month().day().dateSeparator(.dash)) + " " + entry.at.formatted(date: .omitted, time: .standard) + String(format: " · ↓ %.1f ↑ %.1f Mbit/s", entry.downMbit, entry.upMbit))
                .font(.caption).foregroundStyle(.secondary)
            if !entry.connection.isEmpty {
                Text([entry.connection, entry.simPlan, entry.router.isEmpty ? "" : "router \(entry.router)", entry.publicIP.isEmpty ? "" : "public \(entry.publicIP)"]
                        .filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Text("Place").font(.callout)
                TextField("e.g. Hotel, Balcony, Office", text: $place).textFieldStyle(.roundedBorder).accessibilityIdentifier("speedPlace")
                if !knownPlaces.isEmpty {
                    SearchPickButton(items: knownPlaces.map { PickItem(id: $0, name: $0) }, chosen: [place], label: "Pick", tint: blue,
                                     key: "speedPickPlace", isOpen: $picking) { place = $0 }.fixedSize()
                }
            }
            if !entry.router.isEmpty {
                Text("The place is remembered for router \(entry.router): earlier and later tests on it get the same place.").font(.caption2).foregroundStyle(.secondary)
            }
            Text("Comment").font(.callout)
            TextEditor(text: $text).font(.body).frame(height: 110)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.secondary.opacity(0.4)))
                .accessibilityIdentifier("speedComment")
            HStack {
                Spacer()
                Button("Cancel") { if picking { picking = false } else { cancel() } }.keyboardShortcut(.cancelAction)
                Button("Save") { if !picking { save(place, text) } }.buttonStyle(.borderedProminent).tint(blue).keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(14).frame(width: 420)
        .onAppear { text = entry.comment; place = entry.place }
    }
}

struct GraphMark { let secondsAgo: Int; let start: Bool }

private struct Graph: View {
    let title: String
    let unit: String
    let samples: [Double?]
    let colour: Color
    let floorMax: Double?
    var signal = false
    var marks: [GraphMark] = []
    /// Seconds ago of the point being looked at (mouse over, or a click/drag that stays 4 seconds).
    @State private var picked: Int?
    @State private var hold: Task<Void, Never>?
    @State private var showHint = false

    private func pick(_ x: CGFloat, _ width: CGFloat) {
        let ago = Int((59 - x / max(width, 1) * 59).rounded())
        picked = (ago >= 0 && ago < samples.count) ? ago : nil
    }

    var body: some View {
        let values = samples.compactMap { $0 }
        let latest = samples.last ?? nil
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.caption.bold()).foregroundStyle(colour)
                Spacer()
                if let ago = picked, ago < samples.count {
                    let v = samples[samples.count - 1 - ago]
                    Text("\(ago == 0 ? "now" : "\(ago) s ago"): " + (v.map { String(format: signal ? "%.0f %@" : "%.1f %@", $0, unit) } ?? "no answer"))
                        .font(.caption.monospacedDigit().bold()).foregroundStyle(colour)
                } else {
                    Text(latest.map { String(format: signal ? "%.0f %@" : "%.1f %@", $0, unit) } ?? (samples.isEmpty ? "…" : "no answer"))
                        .font(.caption.monospacedDigit())
                }
            }
            Canvas { ctx, size in
                let lo: Double = signal ? -95 : 0
                let hi: Double = signal ? -30 : max(floorMax ?? 1, (values.max() ?? 0) * 1.15)
                func point(_ i: Int, _ v: Double) -> CGPoint {
                    let x = size.width * CGFloat(60 - samples.count + i) / 59
                    let y = size.height * (1 - CGFloat((min(max(v, lo), hi) - lo) / (hi - lo)))
                    return CGPoint(x: x, y: y)
                }
                for sec in stride(from: 10, through: 50, by: 10) {
                    let x = size.width * CGFloat(59 - sec) / 59
                    var g = Path(); g.move(to: CGPoint(x: x, y: 0)); g.addLine(to: CGPoint(x: x, y: size.height))
                    ctx.stroke(g, with: .color(colour.opacity(sec == 30 ? 0.35 : 0.18)), style: StrokeStyle(lineWidth: 0.7, dash: sec == 30 ? [] : [2, 3]))
                }
                for m in marks {
                    let x = size.width * CGFloat(59 - m.secondsAgo) / 59
                    var g = Path(); g.move(to: CGPoint(x: x, y: 0)); g.addLine(to: CGPoint(x: x, y: size.height))
                    ctx.stroke(g, with: .color(.primary.opacity(0.8)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [0.1, 3.5]))
                    ctx.draw(Text(m.start ? "start" : "end").font(.system(size: 8, weight: .bold)).foregroundColor(.primary.opacity(0.8)),
                             at: CGPoint(x: min(max(x, 12), size.width - 12), y: 6))
                }
                var path = Path()
                var open = false
                for (i, v) in samples.enumerated() {
                    guard let v else { open = false; continue }
                    if open { path.addLine(to: point(i, v)) } else { path.move(to: point(i, v)); open = true }
                }
                ctx.stroke(path, with: .color(colour), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                if let ago = picked, ago < samples.count, let v = samples[samples.count - 1 - ago] {
                    let p = point(samples.count - 1 - ago, v)
                    var g = Path(); g.move(to: CGPoint(x: p.x, y: 0)); g.addLine(to: CGPoint(x: p.x, y: size.height))
                    ctx.stroke(g, with: .color(colour.opacity(0.6)), lineWidth: 1)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: .color(colour))
                }
            }
            .overlay(GeometryReader { geo in
                Color.clear.contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let l): hold?.cancel(); pick(l.x, geo.size.width)
                        case .ended: picked = nil
                        }
                    }
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged {
                            hold?.cancel(); pick($0.location.x, geo.size.width)
                            if !UserDefaults.standard.bool(forKey: "graphHintSeen") { showHint = true }
                        }
                        .onEnded { _ in
                            if showHint { UserDefaults.standard.set(true, forKey: "graphHintSeen") }
                            hold = Task { try? await Task.sleep(nanoseconds: 4_000_000_000); if !Task.isCancelled { picked = nil; showHint = false } } })
            })
            .frame(height: 46)
            .background(colour.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
            HStack {
                Text("60 s ago"); Spacer(); Text("30 s ago"); Spacer(); Text("now")
            }.font(.system(size: 9).monospacedDigit()).foregroundStyle(.secondary)
            if showHint {
                Text("Stays 4 seconds, then the newest value comes back.").font(.caption2).foregroundStyle(colour)
            }
        }
    }
}

@MainActor
final class SpeedWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    func show(model: AppModel, runTest: @escaping () -> Void) {
        if window == nil {
            let host = NSHostingController(rootView: SpeedView(model: model, runTest: runTest, close: { [weak self] in self?.window?.close() }))
            let w = NSWindow(contentViewController: host)
            w.title = "Internet speed"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // The view stops reading when it disappears; a fresh view is made at the next opening.
        window?.contentViewController = nil
        window = nil
    }
}
