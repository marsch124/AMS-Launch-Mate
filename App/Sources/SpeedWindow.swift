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
                Graph(title: "Ping", unit: "ms", samples: monitor.ping, colour: Palette.colour(named: "magenta"), floorMax: 50)
                Graph(title: "Wi-Fi signal", unit: "dBm", samples: monitor.signal, colour: Palette.colour(named: "violet"), floorMax: nil, signal: true)
                Graph(title: "Download now", unit: "Mbit/s", samples: monitor.down, colour: blue, floorMax: 10)
                Graph(title: "Upload now", unit: "Mbit/s", samples: monitor.up, colour: Palette.colour(named: "brown"), floorMax: 10)
                Graph(title: "Web address lookup", unit: "ms", samples: monitor.dns, colour: Palette.colour(named: "olive"), floorMax: 50)
                Text("Last 60 seconds, newest on the right. Thin lines every 10 seconds. Download and upload count everything this Mac sends and receives.")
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
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text("Earlier speed tests").font(.caption.bold()).foregroundStyle(blue)
                            Spacer()
                            if !model.speedHistory.isEmpty {
                                Button("Remove history") { model.speedHistory = [] }.controlSize(.small)
                            }
                        }
                        if model.speedHistory.isEmpty {
                            Text("None yet. The last 10 tests are kept on this Mac.").font(.caption).foregroundStyle(.secondary)
                        }
                        ForEach(Array(model.speedHistory.enumerated()), id: \.offset) { _, r in
                            let level = min(SpeedVerdict.download(r.downMbit).level, SpeedVerdict.upload(r.upMbit).level)
                            HStack(spacing: 6) {
                                Image(systemName: mark(level).symbol).foregroundStyle(mark(level).colour).frame(width: 16)
                                Text(r.at.formatted(date: .abbreviated, time: .shortened)).font(.caption)
                                Spacer()
                                Text(String(format: "↓ %.1f   ↑ %.1f Mbit/s", r.downMbit, r.upMbit)).font(.caption.monospacedDigit())
                            }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(12)
        }
        .frame(width: 500, height: 720)
        .onAppear {
            if model.speedRunning { testStart = Date() }
            monitor.start()
            model.network = nil
            model.readNetwork()
        }
        .onDisappear { monitor.stop() }
        .onChange(of: model.speedRunning) { _, running in testStart = running ? Date() : nil }
    }
}

/// A small line graph: the last 60 seconds, newest on the right; a gap where there was no answer.
private struct Graph: View {
    let title: String
    let unit: String
    let samples: [Double?]
    let colour: Color
    let floorMax: Double?
    var signal = false

    var body: some View {
        let values = samples.compactMap { $0 }
        let latest = samples.last ?? nil
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.caption.bold()).foregroundStyle(colour)
                Spacer()
                Text(latest.map { String(format: signal ? "%.0f %@" : "%.1f %@", $0, unit) } ?? (samples.isEmpty ? "…" : "no answer"))
                    .font(.caption.monospacedDigit())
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
                var path = Path()
                var open = false
                for (i, v) in samples.enumerated() {
                    guard let v else { open = false; continue }
                    if open { path.addLine(to: point(i, v)) } else { path.move(to: point(i, v)); open = true }
                }
                ctx.stroke(path, with: .color(colour), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            }
            .frame(height: 46)
            .background(colour.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
            HStack {
                Text("60 s ago"); Spacer(); Text("30 s ago"); Spacer(); Text("now")
            }.font(.system(size: 9).monospacedDigit()).foregroundStyle(.secondary)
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
