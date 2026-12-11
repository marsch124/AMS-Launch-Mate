import Foundation

/// The iPad as a second screen (Sidecar), without System Settings (0.28, his "ipadext").
/// Uses the Mac's own SidecarCore part (the same one Control Centre's Display menu uses).
/// Every call answers in words, never fails silently.
enum SidecarIO {
    private static var manager: NSObject? {
        guard Bundle(path: "/System/Library/PrivateFrameworks/SidecarCore.framework")?.load() == true,
              let cls = NSClassFromString("SidecarDisplayManager") as? NSObject.Type,
              cls.responds(to: NSSelectorFromString("sharedManager")),
              let m = cls.perform(NSSelectorFromString("sharedManager"))?.takeUnretainedValue() as? NSObject
        else { return nil }
        return m
    }

    private static func list(_ m: NSObject, _ key: String) -> [NSObject] {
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
