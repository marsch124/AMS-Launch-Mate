import AppKit
import Carbon.HIToolbox
import LaunchCore

/// The two things the Mac has to allow, once.
enum Permission: CaseIterable, Identifiable {
    /// Input Monitoring: notice two taps on ⌘ and the snippet keywords, in any app.
    case keys
    /// Accessibility: type a snippet's text where the cursor is.
    case typing

    var id: Self { self }
    var title: String {
        switch self {
        case .keys: return "Notice your keys"
        case .typing: return "Type for you"
        }
    }
    var why: String {
        switch self {
        case .keys: return "To notice two taps on ⌘ and your snippet keywords in any app."
        case .typing: return "To type a snippet's text where your cursor is."
        }
    }
    /// The name of the list in System Settings › Privacy & Security.
    var listName: String {
        switch self {
        case .keys: return "Input Monitoring"
        case .typing: return "Accessibility"
        }
    }
    var isGiven: Bool {
        switch self {
        case .keys: return CGPreflightListenEventAccess()
        case .typing: return CGPreflightPostEventAccess()
        }
    }
    /// Asks the Mac (it shows its own question the first time), then opens the right list in System Settings.
    func ask() {
        switch self {
        case .keys: if CGRequestListenEventAccess() { return }
        case .typing: if CGRequestPostEventAccess() { return }
        }
        let pane = self == .keys ? "Privacy_ListenEvent" : "Privacy_Accessibility"
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane) {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Watches the keyboard without changing anything that is typed (listen only).
final class KeyTap {
    /// Counts every key press; the Backspace undo only goes ahead when no other key came in between (0.19).
    var keyCount = 0
    /// Two clean taps on ⌘. Called on the main thread.
    var onDoubleCommand: (() -> Void)?
    /// A snippet keyword was just finished. Called on the main thread.
    var onSnippet: ((Expander.Hit) -> Void)?
    /// Another app took letters away right after a snippet (Alfred expanding the same keyword). Main thread.
    var onDoubleExpansion: (() -> Void)?
    /// False = keywords are not watched right now (the bar is open, snippets are off in the app in front).
    var watchesSnippets: () -> Bool = { true }
    /// Backspace came right after a snippet typed itself: bring its keyword back (0.19). Main thread.
    var onUndoExpansion: ((ExpansionMemory) -> Void)?
    /// The snippet that was just typed by its keyword; only the very next key may undo it.
    private var lastExpansion: ExpansionMemory?
    func rememberExpansion(_ memory: ExpansionMemory?) { lastExpansion = memory }

    private var port: CFMachPort?
    private var expander = Expander(keywords: [])
    private var taps = DoubleTap()
    private var doubles = DoubleExpansion()

    var isRunning: Bool { port != nil }

    /// Looked at every few seconds: the Mac can switch a listener off without saying so (sleep, a busy
    /// moment, a permission change). A switched-off one is switched on again; a dead one is made anew.
    func checkAlive() {
        guard let port else { return }
        if !CFMachPortIsValid(port) || !CGPreflightListenEventAccess() { self.port = nil; _ = start(); onRevive?("The ⌘ and snippet listener (rebuilt)"); return }
        if !CGEvent.tapIsEnabled(tap: port) { CGEvent.tapEnable(tap: port, enable: true); onRevive?("The ⌘ and snippet listener") }
    }
    var onRevive: ((String) -> Void)?

    func setKeywords(from library: Library) { expander = Expander(library: library) }
    func forgetTyped() { expander.reset(); lastExpansion = nil }

    func start() -> Bool {
        if port != nil { return true }
        guard CGPreflightListenEventAccess() else { return false }
        let types: [CGEventType] = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            if let info { Unmanaged<KeyTap>.fromOpaque(info).takeUnretainedValue().handle(type: type, event: event) }
            return Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                                           eventsOfInterest: mask, callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        self.port = port
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0), .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    private func handle(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return
        }
        // What the app types itself is not typing by the user.
        if event.getIntegerValueField(.eventSourceUserData) == Typist.mark { return }
        switch type {
        case .flagsChanged:
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            let flags = event.flags
            let isCommand = code == kVK_Command || code == kVK_RightCommand
            let others = flags.contains(.maskShift) || flags.contains(.maskControl) || flags.contains(.maskAlternate)
            if isCommand, !others {
                let time = Double(event.timestamp) / 1_000_000_000
                if taps.command(down: flags.contains(.maskCommand), at: time) { onDoubleCommand?() }
            } else {
                taps.reset()
            }
        case .keyDown:
            taps.reset()
            keyCount &+= 1
            let time = Double(event.timestamp) / 1_000_000_000
            let code0 = Int(event.getIntegerValueField(.keyboardEventKeycode))
            if code0 == kVK_Delete, event.getIntegerValueField(.keyboardEventAutorepeat) == 0,
               doubles.foreignDelete(at: time) {
                DispatchQueue.main.async { self.onDoubleExpansion?() }
            }
            if let last = lastExpansion {
                lastExpansion = nil   // any key ends the chance; only a plain Backspace uses it
                let f = event.flags
                let held = f.contains(.maskCommand) || f.contains(.maskControl) || f.contains(.maskAlternate)
                let enabled = UserDefaults.standard.object(forKey: "undoExpansion") as? Bool ?? true
                let repeated = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
                if !repeated, UndoExpansion.shouldUndo(last, backspace: code0 == kVK_Delete, withModifiers: held, enabled: enabled) {
                    expander.reset()
                    DispatchQueue.main.async { self.onUndoExpansion?(last) }
                    return
                }
            }
            guard watchesSnippets(), !expander.isEmpty else { expander.reset(); return }
            let flags = event.flags
            if flags.contains(.maskCommand) || flags.contains(.maskControl) { expander.reset(); return }
            let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
            switch code {
            case kVK_Delete: expander.backspace()
            case kVK_Escape, kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow, kVK_Home, kVK_End,
                 kVK_PageUp, kVK_PageDown, kVK_ForwardDelete:
                expander.reset()
            default:
                var length = 0
                var chars = [UniChar](repeating: 0, count: 8)
                event.keyboardGetUnicodeString(maxStringLength: 8, actualStringLength: &length, unicodeString: &chars)
                guard length > 0 else { return }
                doubles.typed()
                if let hit = expander.type(String(utf16CodeUnits: chars, count: length)) {
                    doubles.expanded(at: time)
                    onSnippet?(hit)
                }
            }
        default:   // a mouse click: the cursor may be somewhere else now
            taps.reset()
            expander.reset()
            lastExpansion = nil
        }
    }
}

/// Types into the app in front. The clipboard is never touched.
enum Typist {
    /// Marks the app's own key presses, so the key watcher does not read them as typing by the user.
    static let mark: Int64 = 0x414D534C   // "AMSL"

    private static func press(_ key: Int, flags: CGEventFlags = [], source: CGEventSource?) {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(key), keyDown: down)
            event?.flags = flags
            event?.setIntegerValueField(.eventSourceUserData, value: mark)
            event?.post(tap: .cgSessionEventTap)
        }
    }

    /// Takes `erase` characters away, types the text, then steps `back` characters to the left.
    /// False = the Mac does not allow typing yet; then the text is put on the clipboard so it is not lost.
    @discardableResult
    static func type(_ rendered: Rendered, erase: Int = 0) -> Bool {
        guard CGPreflightPostEventAccess() else {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(rendered.text, forType: .string)
            return false
        }
        let source = CGEventSource(stateID: .combinedSessionState)
        for _ in 0..<erase { press(kVK_Delete, source: source); usleep(1_500) }
        if erase > 0 { usleep(8_000) }
        for step in TypingPlan.steps(for: rendered.text) {
            switch step {
            case .text(let piece):
                let letters = Array(piece.utf16)
                for down in [true, false] {
                    let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)
                    event?.flags = []
                    event?.keyboardSetUnicodeString(stringLength: letters.count, unicodeString: letters)
                    event?.setIntegerValueField(.eventSourceUserData, value: mark)
                    event?.post(tap: .cgSessionEventTap)
                }
            case .newLine:
                // Shift + Return: a new line in the text, never "send" in a chat or mail window.
                press(kVK_Return, flags: .maskShift, source: source)
            }
            usleep(2_000)   // a breath between pieces, so slow apps keep the order
        }
        if let back = rendered.cursorBack, back > 0 {
            usleep(8_000)
            for _ in 0..<back { press(kVK_LeftArrow, source: source); usleep(1_000) }
        }
        return true
    }
}
