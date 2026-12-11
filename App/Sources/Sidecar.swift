import AppKit
import ApplicationServices

/// The iPad as a second screen (Sidecar), without System Settings (0.28, his "ipadext").
/// Uses the Mac's own SidecarCore part (the same one Control Centre's Display menu uses).
/// Every call answers in words, never fails silently.
enum SidecarIO {
    fileprivate static var manager: NSObject? {
        guard Bundle(path: "/System/Library/PrivateFrameworks/SidecarCore.framework")?.load() == true,
              let cls = NSClassFromString("SidecarDisplayManager") as? NSObject.Type,
              cls.responds(to: NSSelectorFromString("sharedManager")),
              let m = cls.perform(NSSelectorFromString("sharedManager"))?.takeUnretainedValue() as? NSObject
        else { return nil }
        return m
    }

    fileprivate static func list(_ m: NSObject, _ key: String) -> [NSObject] {
        guard m.responds(to: NSSelectorFromString(key)) else { return [] }
        return (m.value(forKey: key) as? [NSObject]) ?? []
    }

    private static func name(_ d: NSObject) -> String {
        (d.responds(to: NSSelectorFromString("name")) ? d.value(forKey: "name") as? String : nil) ?? "iPad"
    }

    /// on = extended screen; off = the iPad is an iPad again. Answers (ok, words for the bar).
    static func set(on: Bool, done: @escaping (Bool, String) -> Void) {
        guard let m = manager else { done(false, "This Mac cannot start Sidecar from here"); return }
        let connected = list(m, "connectedDevices")
        let target: NSObject
        if on {
            if let d = connected.first { done(true, "\(name(d)) is already your second screen"); return }
            guard let d = list(m, "devices").first else {
                done(false, "No iPad found — is it awake, near, with Wi-Fi and Bluetooth on?"); return
            }
            target = d
        } else {
            guard let d = connected.first else { done(true, "No iPad screen was on"); return }
            target = d
        }
        let sel = NSSelectorFromString(on ? "connectToDevice:completion:" : "disconnectFromDevice:completion:")
        guard m.responds(to: sel) else { done(false, "This Mac cannot start Sidecar from here"); return }
        typealias Fn = @convention(c) (NSObject, Selector, NSObject, @escaping @convention(block) (NSError?) -> Void) -> Void
        let fn = unsafeBitCast(m.method(for: sel), to: Fn.self)
        let who = name(target)
        var answered = false
        let finish: (Bool, String) -> Void = { ok, words in
            DispatchQueue.main.async { if !answered { answered = true; done(ok, words) } }
        }
        fn(m, sel, target) { error in
            if let error { finish(false, "Could not \(on ? "connect" : "stop") \(who): \(error.localizedDescription)") }
            else { finish(true, on ? "\(who) is your second screen" : "\(who) is an iPad again") }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { finish(false, "\(who) did not answer within 20 seconds") }
    }
}

// MARK: 0.29 — mirror, side, window to the iPad, brightness

extension SidecarIO {
    /// True while an iPad is a Sidecar screen (extended or mirrored).
    static var isOn: Bool {
        guard let m = manager else { return false }
        return !list(m, "connectedDevices").isEmpty
    }

    /// The iPad's screen number, also while it mirrors (then it is not among NSScreen.screens).
    static func displayID() -> CGDirectDisplayID? {
        for s in NSScreen.screens where s.localizedName.localizedCaseInsensitiveContains("Sidecar") {
            if let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID { lastSeen = n; return n }
        }
        guard isOn else { return nil }
        // Mirrored, the iPad is not in NSScreen.screens. 0.29.1: its maker number is NOT the Mac's (0.29 checked that and
        // never found a mirrored iPad, so a desk setup could not stop the mirroring). Now: the screen last seen as Sidecar,
        // else the only not-built-in screen that mirrors, else the one with Sidecar's maker number.
        var ids = [CGDirectDisplayID](repeating: 0, count: 16); var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        let mirroring = ids.prefix(Int(count)).filter { CGDisplayIsBuiltin($0) == 0 && CGDisplayMirrorsDisplay($0) != kCGNullDirectDisplay }
        if let last = lastSeen, mirroring.contains(last) { return last }
        if mirroring.count == 1 { return mirroring[0] }
        return mirroring.first { CGDisplayVendorNumber($0) == sidecarVendor }
    }
    private static var lastSeen: CGDirectDisplayID?
    /// The maker number macOS gives a Sidecar screen (seen 11 Dec 2026 on his MacBook with the iPad mini).
    private static let sidecarVendor: UInt32 = 1633775724

    /// The iPad on as a screen, then `done` once macOS lists its screen (up to 8 s).
    static func ensureOn(done: @escaping (Bool, String) -> Void) {
        if isOn, displayID() != nil { done(true, ""); return }
        set(on: true) { ok, words in
            guard ok else { done(false, words); return }
            var tries = 0
            func look() {
                if displayID() != nil { done(true, words); return }
                tries += 1
                if tries > 32 { done(false, "The iPad screen did not show up"); return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: look)
            }
            look()
        }
    }

    private static func configure(_ edit: (CGDisplayConfigRef?) -> CGError) -> Bool {
        var cfg: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&cfg) == .success else { return false }
        guard edit(cfg) == .success else { CGCancelDisplayConfiguration(cfg); return false }
        return CGCompleteDisplayConfiguration(cfg, .permanently) == .success
    }

    /// 0.29.1: macOS may bring back a remembered mirroring a moment after the iPad connects: look again after 1.5 s.
    static func keepExtended(left: Bool?) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard let id = displayID(), CGDisplayMirrorsDisplay(id) != kCGNullDirectDisplay else { return }
            _ = mirror(false)
            if let left { _ = place(left: left) }
        }
    }

    /// The iPad shows the Mac's main screen (true) or is its own screen again (false).
    static func mirror(_ on: Bool) -> Bool {
        guard let id = displayID() else { return false }
        if (CGDisplayMirrorsDisplay(id) != kCGNullDirectDisplay) == on { return true }
        return configure { CGConfigureDisplayMirrorOfDisplay($0, id, on ? CGMainDisplayID() : kCGNullDirectDisplay) }
    }

    /// The iPad sits left or right of the main screen, tops in line.
    static func place(left: Bool) -> Bool {
        guard mirror(false), let id = displayID() else { return false }
        // Read after un-mirroring: the width in points the iPad has as its own screen.
        let main = CGDisplayBounds(CGMainDisplayID())
        let padWidth = CGDisplayMirrorsDisplay(id) == kCGNullDirectDisplay ? CGDisplayBounds(id).width : CGFloat(CGDisplayPixelsWide(id))
        let x = left ? main.minX - padWidth : main.maxX
        return configure { CGConfigureDisplayOrigin($0, id, Int32(x), Int32(main.minY)) }
    }

    /// The windows of this app (all, or only the front one) move to the iPad, shrunk to fit. Needs Accessibility.
    static func moveWindows(pid: pid_t, onlyFront: Bool) -> Bool {
        guard AXIsProcessTrusted(), let id = displayID(), CGDisplayMirrorsDisplay(id) == kCGNullDirectDisplay,
              let screen = NSScreen.screens.first(where: { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID) == id })
        else { return false }
        let app = AXUIElementCreateApplication(pid)
        var windows: [AXUIElement] = []
        if onlyFront {
            var w: CFTypeRef?
            if AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &w) == .success, let w { windows = [w as! AXUIElement] }
        } else {
            var list: CFTypeRef?
            if AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &list) == .success { windows = (list as? [AXUIElement]) ?? [] }
        }
        guard !windows.isEmpty else { return false }
        // AX counts from the top left of the main screen; AppKit from its bottom left.
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let area = screen.visibleFrame
        var moved = 0
        for w in windows {
            var sizeRef: CFTypeRef?
            var size = CGSize(width: area.width, height: area.height)
            if AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &sizeRef) == .success, let sizeRef {
                AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
            }
            size = CGSize(width: min(size.width, area.width), height: min(size.height, area.height))
            var point = CGPoint(x: area.minX, y: top - area.maxY)
            if let p = AXValueCreate(.cgPoint, &point), AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, p) == .success { moved += 1 }
            if let s = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, s) }
        }
        return moved > 0
    }
}

// MARK: 0.30 — windows in their places (desk setups)

enum WindowPlacer {
    static func number(of screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }

    /// The Mac screen (the one with the menu bar) or the iPad (only as an extended screen).
    static func screen(iPad: Bool) -> NSScreen? {
        if !iPad { return NSScreen.screens.first }
        guard let id = SidecarIO.displayID(), CGDisplayMirrorsDisplay(id) == kCGNullDirectDisplay else { return nil }
        return NSScreen.screens.first { number(of: $0) == id }
    }

    private static func windows(pid: pid_t) -> [AXUIElement] {
        let app = AXUIElementCreateApplication(pid)
        var list: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &list) == .success else { return [] }
        return (list as? [AXUIElement]) ?? []
    }

    /// AX counts from the top left of the menu-bar screen; AppKit from its bottom left.
    private static var top: CGFloat { NSScreen.screens.first?.frame.maxY ?? 0 }

    /// The first window's frame in AppKit numbers.
    static func frame(pid: pid_t) -> NSRect? {
        guard AXIsProcessTrusted() else { return nil }
        // The main window first (not a minimised or small helper window).
        var main: CFTypeRef?
        let mainWindow: AXUIElement? = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXMainWindowAttribute as CFString, &main) == .success
            ? (main as! AXUIElement) : nil
        guard let w = mainWindow ?? windows(pid: pid).first else { return nil }
        var p: CFTypeRef?, s: CFTypeRef?
        guard AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &p) == .success,
              AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &s) == .success, let p, let s else { return nil }
        var point = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &point)
        AXValueGetValue(s as! AXValue, .cgSize, &size)
        return NSRect(x: point.x, y: top - point.y - size.height, width: size.width, height: size.height)
    }

    /// Puts every window of the app at `rect` (AppKit numbers). False when none moved.
    static func place(pid: pid_t, at rect: NSRect) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        var moved = 0
        for w in windows(pid: pid) {
            var point = CGPoint(x: rect.minX, y: top - rect.maxY), size = rect.size
            // Position, size, then position again: some apps refuse a size that would not fit where the window still is.
            if let v = AXValueCreate(.cgPoint, &point) { AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, v) }
            if let v = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, v) }
            if let v = AXValueCreate(.cgPoint, &point), AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, v) == .success { moved += 1 }
        }
        return moved > 0
    }

    /// The running copy of an app, by its path.
    static func running(path: String) -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first { $0.bundleURL?.standardizedFileURL.path == URL(fileURLWithPath: path).standardizedFileURL.path }
    }
}

/// The Mac's own screen brightness (0.29, "bright 40"). DisplayServices is the Mac's private part behind the brightness keys.
enum ScreenBrightness {
    private typealias SetFn = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private static let setter: SetFn? = {
        guard let h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let f = dlsym(h, "DisplayServicesSetBrightness") else { return nil }
        return unsafeBitCast(f, to: SetFn.self)
    }()

    /// The built-in screen (or the main one) to `percent`; false when the Mac refuses.
    static func set(_ percent: Int) -> Bool {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16); var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        let target = ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
        guard let setter else { return false }
        return setter(target, Float(max(0, min(100, percent))) / 100) == 0
    }
}
