import SwiftUI
import AppKit
import Carbon.HIToolbox
import IOKit
import IOKit.hid
import LaunchCore

// The Mac side of what 0.4 adds: the Hyper key on Caps Lock, keys of their own, Apple Shortcuts, the card.

// MARK: The Hyper key's switches (Settings › Keys)

enum HyperSettings {
    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: "hyperOn") }
        set { UserDefaults.standard.set(newValue, forKey: "hyperOn") }
    }
    /// A short tap on Caps Lock alone is Escape (starts on).
    static var tapIsEscape: Bool {
        get { UserDefaults.standard.object(forKey: "hyperTapEscape") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "hyperTapEscape") }
    }
    /// Holding Caps Lock alone for a second shows the card (starts on).
    static var showsCard: Bool {
        get { UserDefaults.standard.object(forKey: "hyperShowsCard") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "hyperShowsCard") }
    }
}

/// The Mac's own key remapping: Caps Lock → F18 while Hyper is on. Other tools' remappings stay as they are.
enum CapsLockSwitch {
    static func read() -> [HyperMapping.Pair] {
        HyperMapping.parse(Shell.run("/usr/bin/hidutil", ["property", "--get", "UserKeyMapping"], seconds: 5))
    }

    /// Sets it and says what the Mac has afterwards.
    @discardableResult
    static func set(on: Bool) -> HyperMapping.State {
        if let new = HyperMapping.change(read(), on: on) {
            _ = Shell.run("/usr/bin/hidutil", ["property", "--set", HyperMapping.json(new)], seconds: 5)
            // 0.8.1: capital letters must never stay on when Caps Lock changes its job (a latched Caps Lock
            // cannot be switched off by a key that is now F18).
            clearCapsLatch()
        }
        return HyperMapping.state(read())
    }

    /// Switches the Mac's "capital letters on" state (and its light) off.
    static func clearCapsLatch() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }
        var connect: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect) == KERN_SUCCESS else { return }
        defer { IOServiceClose(connect) }
        _ = IOHIDSetModifierLockState(connect, Int32(kIOHIDCapsLockState), false)
    }
}

/// Watches for Caps Lock (arriving as F18): held with another key it adds ⌃⌥⇧⌘; tapped alone it is Escape.
/// Unlike the snippet watcher this one changes keys, so the Mac wants the Accessibility permission.
final class HyperTap {
    /// A key was pressed while Hyper is held. True = one of the user's own keys ran: the key goes no further.
    var onOwnKey: ((Int) -> Bool)?
    /// Show (true) or hide the card.
    var onCard: ((Bool) -> Void)?

    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var hyper = HyperKey()
    private var cardTimer: Timer?
    private var cardShown = false
    /// Keys that ran one of the user's own keys: their repeats and their release go no further either.
    private var swallowed = Set<Int>()

    private static let hyperFlags: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]

    var isRunning: Bool { port != nil }

    /// Looked at every few seconds (see KeyTap.checkAlive). This watcher can stop keys, so a dead one must
    /// never stay: a switched-off one is switched on again, a dead one is made anew.
    func checkAlive() {
        guard let port else { return }
        if !CFMachPortIsValid(port) || !CGPreflightPostEventAccess() { stop(); _ = start(); onRevive?("The Hyper key watcher (rebuilt)"); return }
        if !CGEvent.tapIsEnabled(tap: port) { CGEvent.tapEnable(tap: port, enable: true); hyper.reset(); swallowed = []; onRevive?("The Hyper key watcher") }
    }
    var onRevive: ((String) -> Void)?

    func start() -> Bool {
        if port != nil { return true }
        guard CGPreflightPostEventAccess() else { return false }
        let types: [CGEventType] = [.keyDown, .keyUp]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            guard let info else { return Unmanaged.passUnretained(event) }
            let me = Unmanaged<HyperTap>.fromOpaque(info).takeUnretainedValue()
            return me.handle(type: type, event: event) ? Unmanaged.passUnretained(event) : nil
        }
        let info = Unmanaged.passUnretained(self).toOpaque()
        // As early as the Mac allows, so other apps' own Hyper keys see the four keys too.
        var made: CFMachPort?
        for place in [CGEventTapLocation.cghidEventTap, .cgSessionEventTap] {
            made = CGEvent.tapCreate(tap: place, place: .headInsertEventTap, options: .defaultTap,
                                     eventsOfInterest: mask, callback: callback, userInfo: info)
            if made != nil { break }
        }
        guard let made else { return false }
        port = made
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, made, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: made, enable: true)
        return true
    }

    func stop() {
        hideCard()
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port { CGEvent.tapEnable(tap: port, enable: false); CFMachPortInvalidate(port) }
        port = nil; source = nil
        hyper.reset(); swallowed = []
    }

    /// True = the key goes on to the app in front; false = it stops here.
    private func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            hyper.reset(); swallowed = []; hideCard()
            return true
        }
        guard type == .keyDown || type == .keyUp else { return true }
        if event.getIntegerValueField(.eventSourceUserData) == Typist.mark { return true }
        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let time = Double(event.timestamp) / 1_000_000_000
        let down = type == .keyDown

        if code == kVK_F18 {
            if down {
                if !hyper.isDown {
                    hyper.down(at: time)
                    if HyperSettings.showsCard { startCardTimer() }
                }
            } else {
                hideCard()
                if hyper.up(at: time), HyperSettings.tapIsEscape { Self.pressEscape() }
            }
            return false
        }

        if !down, swallowed.remove(code) != nil { return false }
        guard hyper.isDown else { return true }
        if down {
            hyper.otherKey()
            hideCard()
            if swallowed.contains(code) { return false }   // a held key repeating
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0, onOwnKey?(code) == true {
                swallowed.insert(code)
                return false
            }
        }
        event.flags.formUnion(Self.hyperFlags)
        return true
    }

    private func startCardTimer() {
        cardTimer?.invalidate()
        cardTimer = Timer.scheduledTimer(withTimeInterval: hyper.cardAfter, repeats: false) { [weak self] _ in
            guard let self, self.hyper.isAlone else { return }
            self.cardShown = true
            self.onCard?(true)
        }
    }

    private func hideCard() {
        cardTimer?.invalidate()
        cardTimer = nil
        if cardShown { cardShown = false; onCard?(false) }
    }

    private static func pressEscape() {
        let source = CGEventSource(stateID: .combinedSessionState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Escape), keyDown: down)
            event?.flags = []
            event?.setIntegerValueField(.eventSourceUserData, value: Typist.mark)
            event?.post(tap: .cgSessionEventTap)
        }
    }
}

// MARK: Keys of their own

/// Registers every key of the user's own with the Mac and runs what it opens.
@MainActor
final class OwnKeyCenter {
    private let model: AppModel
    private var globals: [GlobalKey] = []
    private var nextNumber: UInt32 = 100
    private var paused = false

    init(model: AppModel) { self.model = model }

    /// Called at the start and after every change to the user's things.
    func register() {
        globals.forEach { $0.unregister() }
        globals = []
        // A test copy never takes keys from the real app.
        guard !paused, AppModel.testFolder == nil else { model.keysTaken = []; return }
        var taken = Set<String>()
        for key in model.library.activeKeys {
            guard let hot = key.key, hot.isUsable else { continue }
            let global = GlobalKey(number: nextNumber)
            nextNumber += 1
            let id = key.id
            if global.register(hot, action: { [weak self] in self?.run(id: id) }) { globals.append(global) }
            else { taken.insert(id) }
        }
        if taken != model.keysTaken { model.keysTaken = taken }
    }

    /// While a new key is being pressed in Settings, no key may fire.
    func pause() { paused = true; register() }
    func resume() { paused = false; register() }

    /// Caps Lock is held and a key was pressed. True = it is one of the user's Hyper keys (and it ran).
    func hyperPressed(keyCode: Int) -> Bool {
        guard !paused, let key = model.library.activeKeys.first(where: {
            $0.key?.keyCode == keyCode && $0.key?.isHyper == true
        }) else { return false }
        // 0.27.2: the key watcher must answer the Mac at once — every key on the Mac waits for it.
        // The work (opening, speaking, noting the use) runs just after, not inside the watcher.
        DispatchQueue.main.async { [weak self] in self?.run(key) }
        return true
    }

    private func run(id: String) {
        if let key = model.library.activeKeys.first(where: { $0.id == id }) { run(key) }
    }

    func run(_ key: OwnKey) {
        model.notePick("key:\(key.id)")
        Self.open(key, in: model.library)
    }

    static func open(_ key: OwnKey, in library: Library) {
        Speaker.say(key.say)
        switch key.kind {
        case .app:
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: key.target), configuration: NSWorkspace.OpenConfiguration())
        case .link:
            if let link = library.activeLinks.first(where: { $0.id == key.target }) { AppDelegate.open(link, speak: Spoken.words(key.say, isOn: true) == nil) }
        case .place:
            NSWorkspace.shared.open(URL(fileURLWithPath: (key.target as NSString).expandingTildeInPath))
        case .web:
            if let url = URL(string: key.target.trimmingCharacters(in: .whitespaces)) { AppDelegate.openLink(url) }
        case .shortcut:
            ShortcutRunner.run(key.target)
        }
    }
}

// MARK: Apple Shortcuts (the Mac's own `shortcuts` tool)

enum ShortcutRunner {
    static func list() -> [String] {
        Shortcuts.parse(list: Shell.run("/usr/bin/shortcuts", ["list"], seconds: 15))
    }

    /// Starts the Shortcut and does not wait for it.
    static func run(_ name: String) {
        guard !AppModel.isDemo else { return }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        task.arguments = ["run", name]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run()
    }
}

// MARK: The card of your keys

@MainActor
final class CardController {
    private let model: AppModel
    private var panel: NSPanel?
    private var monitors: [Any] = []

    init(model: AppModel) { self.model = model }

    var windowNumber: Int? { panel?.isVisible == true ? panel?.windowNumber : nil }
    var isShown: Bool { panel?.isVisible == true }

    /// `sticky`: opened from the bar or the settings page — it stays until Esc or a click.
    func show(sticky: Bool) {
        hide()
        let view = NSHostingView(rootView: CardView(model: model, sticky: sticky))
        let size = view.fittingSize
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.contentView = view
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            p.setFrameOrigin(NSPoint(x: f.midX - size.width / 2, y: f.midY - size.height / 2))
        }
        p.orderFrontRegardless()
        panel = p
        guard sticky else { return }
        let close: (NSEvent) -> Void = { [weak self] _ in Task { @MainActor in self?.hide() } }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown], handler: close) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown], handler: { event in
            close(event); return event
        }) { monitors.append(m) }
    }

    func hide() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors = []
        panel?.orderOut(nil)
        panel = nil
    }
}

private struct CardView: View {
    @ObservedObject var model: AppModel
    let sticky: Bool

    var body: some View {
        let keys = OwnKeys.card(model.library)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label("Your keys", systemImage: "keyboard").font(.headline).foregroundStyle(Palette.keys)
                Spacer(minLength: 12)
                Text(sticky ? "Esc or a click closes" : "Let go to close").font(.caption).foregroundStyle(.secondary)
            }
            if keys.isEmpty {
                Text("No keys yet. Make one in Settings › Keys › New key.").font(.callout).foregroundStyle(.secondary)
            } else {
                let columns = keys.count > 12 ? 2 : 1
                let perColumn = Int((Double(keys.count) / Double(columns)).rounded(.up))
                HStack(alignment: .top, spacing: 18) {
                    ForEach(0..<columns, id: \.self) { c in
                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(Array(keys.dropFirst(c * perColumn).prefix(perColumn))) { key in
                                HStack(spacing: 6) {
                                    Text(key.keyText).font(.callout.monospaced())
                                        .padding(.horizontal, 6).padding(.vertical, 1)
                                        .background(Capsule().fill(Color.secondary.opacity(0.18)))
                                        .frame(minWidth: 86, alignment: .leading)
                                    Image(systemName: key.kind.symbol).foregroundStyle(Palette.keys).frame(width: 18)
                                    Text(OwnKeys.name(of: key, in: model.library)).font(.body).lineLimit(1)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(minWidth: 300, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.keys.opacity(0.6), lineWidth: 1))
        .accessibilityIdentifier("keyCard")
    }
}
