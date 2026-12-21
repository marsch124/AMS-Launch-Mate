import AppKit
import Carbon.HIToolbox
import LaunchCore

// The Mac side of what 0.2 adds: a key of its own, the marked text, battery levels, the speed test,
// day and night.

// MARK: A key of its own (the snippet picker)

/// One key for the whole Mac, through Apple's hot-key service (needs no permission). Another app that took
/// the same key first wins: then `register` says so.
final class GlobalKey {
    private var ref: EventHotKeyRef?
    private static var handlerInstalled = false
    private static var actions: [UInt32: () -> Void] = [:]
    private let number: UInt32

    init(number: UInt32) { self.number = number }

    /// True = the key works. False = another app uses it already.
    @discardableResult
    func register(_ key: HotKey?, action: @escaping () -> Void) -> Bool {
        unregister()
        guard let key, key.isUsable else { return true }
        Self.installHandler()
        Self.actions[number] = action
        let id = EventHotKeyID(signature: OSType(0x414D_534C), id: number)
        let status = RegisterEventHotKey(UInt32(key.keyCode), UInt32(key.modifiers), id, GetEventDispatcherTarget(), 0, &ref)
        if status != noErr { ref = nil; return false }
        return true
    }

    func unregister() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        Self.actions[number] = nil
    }

    private static func installHandler() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let n = id.id
            DispatchQueue.main.async { GlobalKey.actions[n]?() }
            return noErr
        }, 1, &spec, nil, nil)
    }
}

/// The key that opens the bar (Settings › The bar). Off until chosen: the two taps on ⌘ always work too.
enum LauncherKey {
    static var key: HotKey? {
        get {
            guard let data = UserDefaults.standard.data(forKey: "launcherKey"),
                  let k = try? JSONDecoder().decode(HotKey.self, from: data) else { return nil }
            return k
        }
        set {
            if let k = newValue, let data = try? JSONEncoder().encode(k) { UserDefaults.standard.set(data, forKey: "launcherKey") }
            else { UserDefaults.standard.removeObject(forKey: "launcherKey") }
        }
    }
    static var letter: String {
        get { UserDefaults.standard.string(forKey: "launcherKeyLetter") ?? "Space" }
        set { UserDefaults.standard.set(newValue, forKey: "launcherKeyLetter") }
    }
    static var text: String { key.map { $0.text(letter: letter) } ?? "Off" }
}

/// The snippet picker's key, as chosen on Settings › The bar.
enum PickerKey {
    static var key: HotKey? {
        get {
            if UserDefaults.standard.bool(forKey: "pickerKeyOff") { return nil }
            guard let data = UserDefaults.standard.data(forKey: "pickerKey"),
                  let k = try? JSONDecoder().decode(HotKey.self, from: data) else { return .snippetPickerDefault }
            return k
        }
        set {
            UserDefaults.standard.set(newValue == nil, forKey: "pickerKeyOff")
            if let k = newValue, let data = try? JSONEncoder().encode(k) { UserDefaults.standard.set(data, forKey: "pickerKey") }
        }
    }
    static var letter: String {
        get { UserDefaults.standard.string(forKey: "pickerKeyLetter") ?? "P" }
        set { UserDefaults.standard.set(newValue, forKey: "pickerKeyLetter") }
    }
    /// "⌥⌘P", or "Off".
    static var text: String { key.map { $0.text(letter: letter) } ?? "Off" }

    /// NSEvent's modifier keys as the hot-key service counts them.
    static func carbon(_ flags: NSEvent.ModifierFlags) -> Int {
        var m = 0
        if flags.contains(.command) { m |= HotKey.command }
        if flags.contains(.shift) { m |= HotKey.shift }
        if flags.contains(.option) { m |= HotKey.option }
        if flags.contains(.control) { m |= HotKey.control }
        return m
    }
}

// MARK: The text marked in the app in front

enum MarkedText {
    /// Asks the app in front through Accessibility; if it does not tell, a short ⌘C is used and the
    /// clipboard is put back as it was. Calls back on the main thread with "" when nothing is marked.
    static func read(_ done: @escaping (String) -> Void) {
        if let text = viaAccessibility(), !text.isEmpty { done(text); return }
        guard CGPreflightPostEventAccess() else { done(""); return }
        let board = NSPasteboard.general
        let before = board.changeCount
        let saved: [NSPasteboardItem] = (board.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types { if let data = item.data(forType: type) { copy.setData(data, forType: type) } }
            return copy
        }
        let source = CGEventSource(stateID: .combinedSessionState)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: down)
            e?.flags = .maskCommand
            e?.setIntegerValueField(.eventSourceUserData, value: Typist.mark)
            e?.post(tap: .cgSessionEventTap)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            let text = board.changeCount != before ? (board.string(forType: .string) ?? "") : ""
            if board.changeCount != before {
                board.clearContents()
                if !saved.isEmpty { board.writeObjects(saved) }
            }
            done(text)
        }
    }

    private static func viaAccessibility() -> String? {
        let system = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let element = focused else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element as! AXUIElement, kAXSelectedTextAttribute as CFString, &value) == .success
        else { return nil }
        return value as? String
    }
}

// MARK: Battery levels, read in the background

enum BatteryReader {
    static func read() -> [BatteryLevel] {
        // Each tool may hang (system_profiler sometimes does): it gets its time, then the rest is shown anyway.
        let mac = Batteries.mac(pmset: Shell.run("/usr/bin/pmset", ["-g", "batt"], seconds: 5)).map { [$0] } ?? []
        let hid = Batteries.hid(ioreg: Shell.run("/usr/sbin/ioreg", ["-r", "-l", "-k", "BatteryPercent"], seconds: 8))
        let bt = Batteries.bluetooth(profiler: Shell.run("/usr/sbin/system_profiler", ["SPBluetoothDataType"], seconds: 12))
        return Batteries.merge([mac, hid, bt])
    }

    static func run(_ tool: String, _ args: [String]) -> String { Shell.run(tool, args, seconds: 20) }
}

/// Runs one of the Mac's own tools and gives up on it after a time limit, so a stuck tool never stalls the app.
enum Shell {
    static func run(_ tool: String, _ args: [String], seconds: Double) -> String {
        var status: Int32 = 0
        return run(tool, args, seconds: seconds, status: &status)
    }

    static func run(_ tool: String, _ args: [String], seconds: Double, status: inout Int32) -> String {
        status = -1
        let task = Process()
        task.executableURL = URL(fileURLWithPath: tool)
        task.arguments = args
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        task.standardInput = FileHandle.nullDevice
        guard (try? task.run()) != nil else { return "" }
        let killer = DispatchWorkItem {
            if task.isRunning { task.terminate(); HealthLog.write("\((tool as NSString).lastPathComponent) hung and was stopped after \(Int(seconds)) s") }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: killer)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        killer.cancel()
        status = task.terminationStatus
        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: Internet speed test (the Mac's own networkQuality)

enum SpeedTester {
    static func run() -> SpeedResult? {
        let text = Shell.run("/usr/bin/networkQuality", ["-c"], seconds: 60)
        return SpeedResult.parse(json: Data(text.utf8))
    }
}

// MARK: Network lines (0.14): addresses, Wi-Fi, ping

enum NetworkReader {
    static func read() -> NetworkInfo {
        var ip = ""
        for port in ["en0", "en1"] where ip.isEmpty {
            ip = Shell.run("/usr/sbin/ipconfig", ["getifaddr", port], seconds: 3).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let wifi = NetworkInfo.wifi(profiler: Shell.run("/usr/sbin/system_profiler", ["SPAirPortDataType"], seconds: 12))
        let ping = NetworkInfo.ping(output: Shell.run("/sbin/ping", ["-c", "3", "-q", "-t", "6", "1.1.1.1"], seconds: 10))
        let pub = NetworkInfo.cleanAddress(Shell.run("/usr/bin/curl", ["-s", "-m", "5", "https://api.ipify.org"], seconds: 7))
        var info = NetworkInfo(localIP: ip, publicIP: pub, wifi: wifi, pingMs: ping.ms, pingReceived: ping.received, pingSent: ping.sent)
        info.router = NetworkExtras.router(route: Shell.run("/sbin/route", ["-n", "get", "default"], seconds: 3))
        info.dnsServer = NetworkExtras.dnsServer(scutil: Shell.run("/usr/sbin/scutil", ["--dns"], seconds: 3))
        info.dnsMs = NetworkExtras.dnsMs(dig: Shell.run("/usr/bin/dig", ["+tries=1", "+time=2", "x\(Int.random(in: 100000...999999)).apple.com"], seconds: 4))
        return info
    }
}

// MARK: Day and night for the whole Mac

enum DayNight {
    /// Asks System Events to switch (the Mac asks once whether Launch Mate may). False = it did not work.
    @discardableResult
    static func toggle() -> Bool {
        var error: NSDictionary?
        NSAppleScript(source: "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode")?
            .executeAndReturnError(&error)
        return error == nil
    }
}

// MARK: Timer finished window (0.5.1): large, rounded, bright green, blinking, with icons

final class TimerDoneWindow {
    private var panel: NSPanel?
    private var blink: Timer?
    private var keys: Any?

    func show(_ seconds: Int, note: String? = nil) {
        close()
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = NSSize(width: screen.width * 0.6, height: screen.height * 0.66)
        let frame = NSRect(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2, width: size.width, height: size.height)
        let p = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .screenSaver
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let view = NSView(frame: NSRect(origin: .zero, size: size))
        view.wantsLayer = true
        view.layer?.cornerRadius = min(size.width, size.height) * 0.12
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        view.layer?.borderWidth = 10
        view.layer?.borderColor = NSColor.white.withAlphaComponent(0.85).cgColor
        let h = size.height
        func symbol(_ name: String, _ pt: CGFloat, _ x: CGFloat, _ y: CGFloat, tint: NSColor) {
            let cfg = NSImage.SymbolConfiguration(pointSize: pt, weight: .bold)
            guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) else { return }
            let v = NSImageView(image: img)
            v.contentTintColor = tint
            v.frame = NSRect(x: x - pt * 0.7, y: y, width: pt * 1.4, height: pt * 1.2)
            view.addSubview(v)
        }
        func label(_ text: String, _ fontSize: CGFloat, _ y: CGFloat, _ weight: NSFont.Weight = .bold, _ alpha: CGFloat = 1) {
            let t = NSTextField(labelWithString: text)
            t.font = .systemFont(ofSize: fontSize, weight: weight, width: .standard)
            t.textColor = NSColor.black.withAlphaComponent(alpha)
            t.alignment = .center
            t.frame = NSRect(x: 20, y: y, width: size.width - 40, height: fontSize * 1.3)
            view.addSubview(t)
        }
        let ink = NSColor(srgbRed: 0.0, green: 0.3, blue: 0.08, alpha: 1)
        symbol("bell.fill", h * 0.1, size.width * 0.14, h * 0.74, tint: ink)
        symbol("bell.fill", h * 0.1, size.width * 0.86, h * 0.74, tint: ink)
        symbol("timer", h * 0.2, size.width / 2, h * 0.66, tint: ink)
        label("Timer finished", h * 0.15, h * 0.44)
        label("Time is up: \(TimerAsk.words(seconds))", h * 0.06, h * 0.32, .semibold, 0.8)
        if let note { label(note, h * 0.034, h * 0.245, .medium, 0.7) }   // 0.19: "It ended at 14:05, while … was closed."
        // A white, rounded "OK" capsule with a tick.
        let capW = size.width * 0.26, capH = h * 0.12
        let cap = NSView(frame: NSRect(x: (size.width - capW) / 2, y: h * 0.11, width: capW, height: capH))
        cap.wantsLayer = true
        cap.layer?.cornerRadius = capH / 2
        cap.layer?.backgroundColor = NSColor.white.cgColor
        view.addSubview(cap)
        let tick = NSImage.SymbolConfiguration(pointSize: capH * 0.5, weight: .bold)
        if let img = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)?.withSymbolConfiguration(tick) {
            let v = NSImageView(image: img)
            v.contentTintColor = ink
            v.frame = NSRect(x: capW * 0.16, y: capH * 0.2, width: capH * 0.6, height: capH * 0.6)
            cap.addSubview(v)
        }
        let ok = NSTextField(labelWithString: "OK")
        ok.font = .systemFont(ofSize: capH * 0.45, weight: .bold)
        ok.textColor = ink
        ok.frame = NSRect(x: capW * 0.16 + capH * 0.75, y: capH * 0.22, width: capW * 0.6, height: capH * 0.6)
        cap.addSubview(ok)
        label("Click anywhere or press any key", h * 0.032, h * 0.04, .medium, 0.6)
        let closer = NSButton(frame: view.bounds)
        closer.isTransparent = true
        closer.target = self
        closer.action = #selector(dismiss)
        view.addSubview(closer)
        p.contentView = view
        p.orderFrontRegardless()
        panel = p
        var on = false
        let bright = NSColor(srgbRed: 0.1, green: 1.0, blue: 0.2, alpha: 1)
        let pale = NSColor(srgbRed: 0.62, green: 1.0, blue: 0.66, alpha: 1)
        var beats = 0
        blink = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { _ in
            on.toggle()
            view.layer?.backgroundColor = (on ? bright : pale).cgColor
            beats += 1
            if beats % 6 == 1 { (NSSound(named: "Glass") ?? NSSound(named: "Ping"))?.play() }
        }
        blink?.fire()
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] _ in self?.dismiss(); return nil }
    }

    @objc private func dismiss() { close() }

    func close() {
        blink?.invalidate(); blink = nil
        if let keys { NSEvent.removeMonitor(keys) }
        keys = nil
        panel?.orderOut(nil); panel = nil
    }
}

// MARK: Step splash (0.48): the whole screen, green when a focus step is done, dark yellow when the next one starts

final class StepSplash {
    enum Kind { case done, start }
    private var panels: [NSPanel] = []
    private var pulse: Timer?
    private var auto: Timer?
    private var keys: Any?
    private var then: (() -> Void)?

    var isShowing: Bool { !panels.isEmpty }

    /// `then` runs when this splash closes (by a click, a key or by itself) — used to show the "starts" splash after the "done" one.
    func show(_ kind: Kind, title: String, line: String, note: String, symbol: String, then: (() -> Void)? = nil) {
        close(runThen: false)
        self.then = then
        let strong = kind == .done ? NSColor(srgbRed: 0.05, green: 0.72, blue: 0.20, alpha: 1) : NSColor(srgbRed: 0.90, green: 0.62, blue: 0.0, alpha: 1)
        let soft = kind == .done ? NSColor(srgbRed: 0.10, green: 0.58, blue: 0.18, alpha: 1) : NSColor(srgbRed: 0.76, green: 0.50, blue: 0.0, alpha: 1)
        let ink = kind == .done ? NSColor(srgbRed: 0.0, green: 0.22, blue: 0.05, alpha: 1) : NSColor(srgbRed: 0.18, green: 0.09, blue: 0.0, alpha: 1)
        var views: [NSView] = []
        for screen in NSScreen.screens {
            let f = screen.frame
            let p = NSPanel(contentRect: f, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false, screen: screen)
            p.level = .screenSaver
            p.isOpaque = true
            p.backgroundColor = strong
            p.hasShadow = false
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            let h = f.height
            func label(_ t: String, _ size: CGFloat, _ weight: NSFont.Weight, _ alpha: CGFloat = 1) -> NSTextField {
                let l = NSTextField(wrappingLabelWithString: t)
                l.font = .systemFont(ofSize: size, weight: weight)
                l.textColor = ink.withAlphaComponent(alpha)
                l.alignment = .center
                l.preferredMaxLayoutWidth = f.width * 0.8
                return l
            }
            let cfg = NSImage.SymbolConfiguration(pointSize: h * 0.2, weight: .bold)
            let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) ?? NSImage())
            icon.contentTintColor = ink
            var parts: [NSView] = [icon, label(title, h * 0.11, .heavy), label(line, h * 0.05, .semibold, 0.85)]
            if !note.isEmpty { parts.append(label(note, h * 0.04, .medium, 0.8)) }
            parts.append(label("Click anywhere or press any key", h * 0.022, .medium, 0.55))
            let stack = NSStackView(views: parts)
            stack.orientation = .vertical
            stack.alignment = .centerX
            stack.spacing = h * 0.025
            stack.frame = NSRect(x: 0, y: 0, width: f.width, height: f.height)
            stack.translatesAutoresizingMaskIntoConstraints = true
            let root = NSView(frame: NSRect(origin: .zero, size: f.size))
            root.wantsLayer = true
            root.layer?.backgroundColor = strong.cgColor
            stack.setFrameSize(stack.fittingSize)
            stack.frame.origin = NSPoint(x: (f.width - stack.frame.width) / 2, y: (f.height - stack.frame.height) / 2)
            root.addSubview(stack)
            let closer = NSButton(frame: root.bounds)
            closer.isTransparent = true
            closer.target = self
            closer.action = #selector(dismiss)
            root.addSubview(closer)
            p.contentView = root
            p.orderFrontRegardless()
            panels.append(p)
            views.append(root)
        }
        var on = false, beats = 0
        pulse = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { _ in
            on.toggle()
            for v in views { v.layer?.backgroundColor = (on ? soft : strong).cgColor }
            beats += 1
            if beats % 5 == 1, beats <= 11 {   // loud: three times
                (NSSound(named: kind == .done ? "Hero" : "Glass") ?? NSSound(named: "Ping"))?.play()
            }
        }
        pulse?.fire()
        auto = Timer.scheduledTimer(withTimeInterval: kind == .done ? 8 : 12, repeats: false) { [weak self] _ in self?.close() }
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] _ in self?.close(); return nil }
    }

    @objc private func dismiss() { close() }

    func close(runThen: Bool = true) {
        pulse?.invalidate(); pulse = nil
        auto?.invalidate(); auto = nil
        if let keys { NSEvent.removeMonitor(keys) }
        keys = nil
        panels.forEach { $0.orderOut(nil) }
        panels = []
        let next = then
        then = nil
        if runThen { next?() }
    }
}
