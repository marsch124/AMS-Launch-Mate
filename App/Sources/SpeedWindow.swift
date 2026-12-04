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
    private let blue = Palette.colour(for: .answer)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Internet speed").font(.title3.bold()).foregroundStyle(blue)
                Spacer()
                Button("Close", action: close).keyboardShortcut(.cancelAction)
            }
            GroupBox {
                VStack(alignment: .leading, spacing: 4) {
                    if model.speedRunning {
                        Label("Testing… about 20 seconds. The graphs show the load.", systemImage: "hourglass")
                    } else if let s = model.speed {
                        ForEach(s.result.lines, id: \.self) { Text($0).font(.body.monospacedDigit()) }
                        Text("Speed test at \(s.at.formatted(date: .omitted, time: .shortened))").font(.caption).foregroundStyle(.secondary)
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
                VStack(alignment: .leading, spacing: 2) {
                    if let n = model.network {
                        ForEach(Array(n.info.lines.enumerated()), id: \.offset) { Text($0.element.title).font(.callout) }
                    } else {
                        Text("Looking at the network…").foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            Graph(title: "Ping", unit: "ms", samples: monitor.ping, colour: Palette.colour(named: "green"), floorMax: 50)
            Graph(title: "Wi-Fi signal", unit: "dBm", samples: monitor.signal, colour: Palette.colour(named: "violet"), floorMax: nil, signal: true)
            Graph(title: "Download now", unit: "Mbit/s", samples: monitor.down, colour: blue, floorMax: 10)
            Graph(title: "Upload now", unit: "Mbit/s", samples: monitor.up, colour: Palette.colour(named: "orange"), floorMax: 10)
            Text("Last 60 seconds. Download and upload count everything this Mac sends and receives.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 480)
        .onAppear {
            monitor.start()
            model.network = nil
            model.readNetwork()
        }
        .onDisappear { monitor.stop() }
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
