import SwiftUI
import AppKit
import CoreAudio
import IOBluetooth
import LaunchCore

// 0.19, lane "commands": a to-do for PARAGON, quitting apps from the bar, the Mac's restart / shut down / log out
// dialogs, ejecting disks, mute, AirPods and other Bluetooth devices, and timers kept over a quit.

// MARK: How a short word in the top right corner looks

enum BarNoteTone {
    /// Green with a tick: it worked.
    case good
    /// Grey, still going: "Connecting…".
    case busy
    /// Amber: it did not work, look at it.
    case warn

    var symbol: String {
        switch self {
        case .good: return "checkmark.circle"
        case .busy: return "ellipsis.circle"
        case .warn: return "exclamationmark.triangle.fill"
        }
    }
    var colour: Color {
        switch self {
        case .good: return .green
        case .busy: return .secondary
        case .warn: return Palette.colour(named: "amber")
        }
    }
}

// MARK: What the bar shows for the lines of this file

enum Commands2 {
    /// The ready-made Mac commands (Restart, Shut down, Log out, Eject, Mute / Unmute), found by name.
    static func candidates() -> [Candidate] {
        let muted = SoundMute.isMuted()
        return MacCommand2.allCases.map { $0.candidate(muted: muted) }
    }

    static func symbol(for line: Candidate) -> String? {
        if line.id.hasPrefix("para:add:") { return "checklist" }
        if line.id == "para:hint" { return "checklist" }
        if line.id.hasPrefix("bt:") { return "dot.radiowaves.left.and.right" }
        if line.id.hasPrefix("quit:") { return "xmark.circle" }   // only when the app's own icon is gone
        if line.id.hasPrefix("cmd2:"), let c = MacCommand2(rawValue: String(line.id.dropFirst(5))) {
            return c == .mute && line.title == "Unmute" ? "speaker.wave.2" : c.symbol
        }
        return nil
    }

    /// "Quit Safari" shows Safari's own icon.
    static func appIcon(for line: Candidate) -> NSImage? {
        guard line.id.hasPrefix("quit:"),
              let app = NSRunningApplication.runningApplications(withBundleIdentifier: String(line.id.dropFirst(5))).first,
              let url = app.bundleURL else { return nil }
        return Icons.icon(forFile: url.path)
    }

    /// What Return does; "" = nothing; nil = the usual words.
    static func verb(for line: Candidate) -> String? {
        let id = line.id
        if id.hasPrefix("para:add:") { return "Add" }
        if id == "para:hint" || id == "bt:none" { return "" }
        if id == "bt:reading" { return "Wait" }
        if id.hasPrefix("quit:") { return "Quit" }
        if id.hasPrefix("bt:connect:") { return "Connect" }
        if id.hasPrefix("bt:disconnect:") { return "Disconnect" }
        if id == "cmd2:eject" { return "Eject" }
        if id.hasPrefix("bright:") { return "Set" }   // 0.29
        if id == "desk:new" || id == "plan:new" { return "Open" }
        if id.hasPrefix("plan:") && id != "plan:skip" && id != "plan:stop" { return "Start" }   // 0.38
        if id == "cmd2:mute" { return line.title }
        return nil
    }

    /// The strip of keys under the lines; nil = the usual one.
    static func keyLine(for line: Candidate) -> String? {
        let id = line.id
        if id.hasPrefix("para:add:") { return "↩ Add to PARAGON  ·  Esc Close" }
        if id == "para:hint" { return "Type todo and then what to do  ·  Esc Close" }
        if id.hasPrefix("quit:") { return "↩ Quit  ·  ⌘↩ Force quit" }
        if id.hasPrefix("bt:connect:") { return "↩ Connect  ·  ↑ ↓ Move  ·  Esc Close" }
        if id.hasPrefix("bt:disconnect:") { return "↩ Disconnect  ·  ↑ ↓ Move  ·  Esc Close" }
        return nil
    }

    /// The grey words of this line are an amber warning.
    static func isWarning(_ line: Candidate) -> Bool { line.detail == ParagonCapture.missingDetail }
}

/// Does any app on the Mac take amspara:// links? Asked at most every 20 seconds.
enum ParagonLink {
    private static var asked = Date.distantPast
    private static var answer = false
    static var isThere: Bool {
        if Date().timeIntervalSince(asked) > 20 {
            asked = Date()
            answer = URL(string: "amspara://capture").flatMap { NSWorkspace.shared.urlForApplication(toOpen: $0) } != nil
        }
        return answer
    }
}

// MARK: The apps that are running (most recently used first)

enum RunningApps {
    private static var used: [String: Date] = [:]
    private static var started = false

    /// Starts noting which app comes to the front.
    static func start() {
        guard !started else { return }
        started = true
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { n in
            if let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, let id = app.bundleIdentifier {
                used[id] = Date()
            }
        }
        if let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier { used[front] = Date() }
    }

    /// Only apps with a Dock icon, newest use first; the rest by the time they were opened.
    static func list() -> [RunningApp] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.localizedName != nil }
            .sorted {
                let a = used[$0.bundleIdentifier!] ?? $0.launchDate ?? .distantPast
                let b = used[$1.bundleIdentifier!] ?? $1.launchDate ?? .distantPast
                return a > b
            }
            .map { RunningApp(bundleID: $0.bundleIdentifier!, name: $0.localizedName!) }
    }

    /// Launch Mate itself and Finder are never offered.
    static var never: Set<String> { [Bundle.main.bundleIdentifier ?? "", "com.apple.finder"] }
}

// MARK: Lines made while typing

extension AppModel {
    /// The lines for a to-do, a quit, and a Bluetooth ask (they stand before the ranked ones).
    func commands2Lines(for typed: String) -> [Candidate] {
        var out: [Candidate] = []
        switch ParagonCapture.parse(typed) {
        case .none: break
        case .hint:
            out.append(Candidate(id: "para:hint", kind: .answer, title: ParagonCapture.hintTitle, detail: "PARAGON"))
        case .add(let words):
            out.append(Candidate(id: "para:add:\(words)", kind: .command, title: "Add to PARAGON: \(words)",
                                 detail: ParagonLink.isThere ? "Goes to PARAGON's inbox" : ParagonCapture.missingDetail))
        }
        let running = AppModel.isDemo
            ? [RunningApp(bundleID: "com.apple.Safari", name: "Safari"), RunningApp(bundleID: "com.apple.mail", name: "Mail")]
            : RunningApps.list()
        if let apps = QuitAsk.match(typed, running: running, exclude: RunningApps.never) {
            for a in apps.prefix(14) {
                out.append(Candidate(id: "quit:\(a.bundleID)", kind: .command, title: "Quit \(a.name)", detail: "Open now"))
            }
        }
        if BluetoothAsk.parse(typed) != nil {
            DispatchQueue.main.async { self.readBluetooth() }
            if let devices = btDevices {
                let found = BluetoothAsk.lines(typed, devices: devices)
                for d in found.prefix(14) {
                    out.append(Candidate(id: "bt:\(d.connected ? "disconnect" : "connect"):\(d.address)", kind: .command, title: d.title,
                                         detail: d.connected ? "Connected now" : "Paired, not connected"))
                }
                if found.isEmpty { out.append(Candidate(id: "bt:none", kind: .answer, title: "No paired Bluetooth device fits", detail: "Bluetooth")) }
            } else {
                out.append(Candidate(id: "bt:reading", kind: .answer, title: "Looking at the Bluetooth devices…", detail: "Bluetooth"))
            }
        }
        return out
    }

    /// Reads the paired Bluetooth devices in the background (at most every 5 seconds).
    func readBluetooth() {
        if AppModel.isDemo {
            btDevices = [BluetoothDevice(address: "00-00-00-00-00-01", name: "AirPods Pro", connected: false),
                         BluetoothDevice(address: "00-00-00-00-00-02", name: "Magic Keyboard", connected: true)]
            return
        }
        guard !btReading, Date().timeIntervalSince(btReadAt) > 5 else { return }
        btReading = true
        btReadAt = Date()
        Task.detached(priority: .utility) {
            let found = BluetoothIO.paired()
            await MainActor.run {
                self.btDevices = found ?? self.btDevices ?? []
                self.btReading = false
            }
        }
    }
}

// MARK: What a pick does

@MainActor
enum Commands2Runner {
    /// True = this line is one of ours and was dealt with.
    static func run(_ line: Candidate, alt: Bool, bar: BarController, model: AppModel) -> Bool {
        let id = line.id
        if id == "para:hint" || id == "bt:none" || id == "bt:reading" { return true }
        if id.hasPrefix("para:add:") { sendToParagon(String(id.dropFirst("para:add:".count)), bar: bar, line: line); return true }
        guard id.hasPrefix("quit:") || id.hasPrefix("cmd2:") || id.hasPrefix("bt:") else { return false }
        model.notePick(id, typed: bar.state.typed)
        if id.hasPrefix("quit:") { quit(bundleID: String(id.dropFirst(5)), force: alt, bar: bar) }
        else if id.hasPrefix("bt:") { bluetooth(id, bar: bar, model: model) }
        else if let c = MacCommand2(rawValue: String(id.dropFirst(5))) { macCommand(c, bar: bar) }
        return true
    }

    // To-do: the link opens without bringing PARAGON to the front.
    private static func sendToParagon(_ words: String, bar: BarController, line: Candidate) {
        guard let url = URL(string: ParagonCapture.link(for: words)), NSWorkspace.shared.urlForApplication(toOpen: url) != nil else {
            NSSound.beep()
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.open(url, configuration: config) { _, _ in }
        bar.flash("Sent to PARAGON")
    }

    private static func quit(bundleID: String, force: Bool, bar: BarController) {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else { NSSound.beep(); return }
        bar.close()
        guard force else { app.terminate(); return }
        let name = app.localizedName ?? "this app"
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Force quit \(name)?"
        alert.informativeText = "Unsaved changes are lost."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Force quit")
        alert.buttons[1].hasDestructiveAction = true
        if alert.runModal() == .alertSecondButtonReturn { app.forceTerminate() }
    }

    private static func macCommand(_ c: MacCommand2, bar: BarController) {
        switch c {
        case .restart, .shutdown, .logout:
            bar.close()
            let code = c == .restart ? "rrst" : c == .shutdown ? "rsdn" : "logo"
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.15) {
                if !LoginWindow.send(code) { DispatchQueue.main.async { NSSound.beep() } }
            }
        case .eject:
            bar.state.noteTone = .busy
            bar.state.note = "Ejecting…"
            Task.detached {
                let r = DiskEjector.run()
                let m = DiskEject.message(ejected: r.ejected, failed: r.failed)
                await MainActor.run { if bar.isOpen { bar.flash(m.text, tone: m.ok ? .good : .warn) } }
            }
        case .mute:
            Task { @MainActor in
                let nowMuted = SoundMute.toggle()
                do { if bar.isOpen { bar.flash(nowMuted == nil ? "Could not change the sound" : nowMuted! ? "Muted" : "Unmuted",
                                                                 tone: nowMuted == nil ? .warn : .good) } }
            }
        }
    }

    private static func bluetooth(_ id: String, bar: BarController, model: AppModel) {
        let parts = id.split(separator: ":", maxSplits: 2).map(String.init)
        guard parts.count == 3 else { return }
        let connect = parts[1] == "connect"
        let address = parts[2]
        bar.state.noteTone = .busy
        bar.state.note = connect ? "Connecting…" : "Disconnecting…"
        Task.detached {
            let ok = AppModel.isDemo ? true : BluetoothIO.set(address: address, connect: connect)
            await MainActor.run {
                model.btReadAt = .distantPast
                guard bar.isOpen else { return }
                if ok { bar.flash(connect ? "Connected" : "Disconnected") }
                else { bar.flash(connect ? "Could not connect — is it switched on and near?" : "Could not disconnect", tone: .warn) }
            }
        }
    }
}

// MARK: The Mac's own restart / shut down / log out dialogs

enum LoginWindow {
    private static func code(_ s: String) -> FourCharCode { s.utf8.reduce(0) { $0 << 8 | FourCharCode($1) } }

    /// Sends the login window an Apple event that SHOWS the Mac's own question (with its countdown):
    /// "rrst" = show restart dialog, "rsdn" = show shut down dialog, "logo" = log out (the Mac asks first).
    static func send(_ eventCode: String) -> Bool {
        let target = NSAppleEventDescriptor(bundleIdentifier: "com.apple.loginwindow")
        let event = NSAppleEventDescriptor(eventClass: code("aevt"), eventID: code(eventCode), targetDescriptor: target,
                                           returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        do {
            _ = try event.sendEvent(options: [.noReply, .neverInteract], timeout: 10)
            return true
        } catch { return false }
    }
}

// MARK: Disks

enum DiskEjector {
    /// Ejects every external disk and disk image. At most 40 seconds; on a timeout "a disk" is named as in use.
    static func run() -> (ejected: Int, failed: [String]) {
        Limited.run(seconds: 40) {
            let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsInternalKey, .volumeIsEjectableKey, .volumeIsRemovableKey, .volumeIsLocalKey]
            let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
            var ejected = 0
            var failed: [String] = []
            for url in urls {
                let v = try? url.resourceValues(forKeys: Set(keys))
                let volume = DiskVolume(name: v?.volumeName ?? url.lastPathComponent, path: url.path, isInternal: v?.volumeIsInternal ?? true,
                                        isEjectable: v?.volumeIsEjectable ?? false, isRemovable: v?.volumeIsRemovable ?? false)
                guard v?.volumeIsLocal != false, DiskEject.shouldEject(volume) else { continue }   // never network shares
                do { try NSWorkspace.shared.unmountAndEjectDevice(at: url); ejected += 1 } catch { failed.append(volume.name) }
            }
            return (ejected, failed)
        } ?? (0, ["a disk"])
    }
}

// MARK: Sound

enum SoundMute {
    /// Fast read of the Mac's output mute (so the line says Mute or Unmute at once). False when the device does not tell.
    static func isMuted() -> Bool {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr else { return false }
        for element in [kAudioObjectPropertyElementMain, 1] {
            var mute = UInt32(0)
            var s = UInt32(MemoryLayout<UInt32>.size)
            var a = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
            if AudioObjectHasProperty(device, &a), AudioObjectGetPropertyData(device, &a, 0, nil, &s, &mute) == noErr { return mute != 0 }
        }
        return false
    }

    /// Flips the mute and says what it is now; nil = it did not work.
    static func toggle() -> Bool? {
        var error: NSDictionary?
        let result = NSAppleScript(source: "set m to output muted of (get volume settings)\nset volume output muted (not m)\nreturn (not m)")?
            .executeAndReturnError(&error)
        guard error == nil, let r = result else { return nil }
        return r.booleanValue
    }
}

// MARK: Bluetooth (always off the main thread, 10 seconds at most)

enum BluetoothIO {
    static func paired() -> [BluetoothDevice]? {
        Limited.run(seconds: 10) {
            let list = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? []
            return list.compactMap { d -> BluetoothDevice? in
                guard let address = d.addressString, !address.isEmpty else { return nil }
                return BluetoothDevice(address: address, name: d.name ?? address, connected: d.isConnected())
            }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    static func set(address: String, connect: Bool) -> Bool {
        Limited.run(seconds: 10) {
            guard let d = IOBluetoothDevice(addressString: address) else { return false }
            return (connect ? d.openConnection() : d.closeConnection()) == kIOReturnSuccess
        } ?? false
    }
}

/// Runs work on another thread and waits for it at most `seconds`; nil = it took too long (the work is left alone).
enum Limited {
    private final class Box<T>: @unchecked Sendable { var value: T? }

    static func run<T>(seconds: Double, _ work: @escaping () -> T) -> T? {
        let box = Box<T>()
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async {
            box.value = work()
            done.signal()
        }
        return done.wait(timeout: .now() + seconds) == .success ? box.value : nil
    }
}

// MARK: Timers kept over a quit (timers.json in the data folder)

/// 0.38: the running plan, kept on this Mac (UserDefaults "planRun"), so a quit or restart does not lose it.
enum PlanKeeper {
    static func load() -> PlanRun? {
        guard !AppModel.isDemo, let data = UserDefaults.standard.data(forKey: "planRun") else { return nil }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        guard let run = try? d.decode(PlanRun.self, from: data), !run.steps.isEmpty else { return nil }
        return run
    }
    private static var logFile: URL { AppModel.dataFolder.appendingPathComponent("plan-log.json") }
    static func loadLog() -> [PlanDone] {
        guard !AppModel.isDemo, let data = try? Data(contentsOf: logFile) else { return [] }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        return (try? d.decode([PlanDone].self, from: data)) ?? []
    }
    static func saveLog(_ log: [PlanDone]) {
        guard !AppModel.isDemo else { return }
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        guard let data = try? e.encode(log) else { return }
        try? FileManager.default.createDirectory(at: AppModel.dataFolder, withIntermediateDirectories: true)
        try? data.write(to: logFile, options: .atomic)
    }
    static func save(_ run: PlanRun?) {
        guard !AppModel.isDemo else { return }
        guard let run else { UserDefaults.standard.removeObject(forKey: "planRun"); return }
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        if let data = try? e.encode(run) { UserDefaults.standard.set(data, forKey: "planRun") }
    }
}

enum TimerKeeper {
    private static var file: URL { AppModel.dataFolder.appendingPathComponent("timers.json") }

    static func load() -> [SavedTimer] {
        guard !AppModel.isDemo, let data = try? Data(contentsOf: file) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([SavedTimer].self, from: data)) ?? []
    }

    /// Written at every start and stop.
    static func save(_ timers: [(id: String, end: Date)], _ lengths: [String: Int]) {
        guard !AppModel.isDemo else { return }
        let saved = timers.map { SavedTimer(id: $0.id, end: $0.end, length: lengths[$0.id] ?? Int($0.end.timeIntervalSinceNow.rounded())) }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(saved) else { return }
        try? FileManager.default.createDirectory(at: AppModel.dataFolder, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }
}
