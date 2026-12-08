import Foundation

// What 0.19 adds, lane "commands": a to-do for PARAGON, timers that survive a restart, quitting apps,
// Bluetooth connect / disconnect, ejecting disks, and the words of the new Mac commands.

// MARK: To-do for PARAGON ("todo buy milk")

public enum ParagonCapture {
    public enum Ask: Equatable {
        case none
        /// Only "todo" typed.
        case hint
        /// "todo buy milk", "task buy milk", "td buy milk" → "buy milk".
        case add(String)
    }

    public static let hintTitle = "todo, then what to do — it goes to PARAGON's inbox"
    public static let missingDetail = "PARAGON is not on this Mac"

    public static func parse(_ typed: String) -> Ask {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        let first = t.prefix { !$0.isWhitespace }
        let key = Match.plain(String(first))
        guard ["todo", "task", "td"].contains(key) else { return .none }
        let rest = t.dropFirst(first.count).trimmingCharacters(in: .whitespacesAndNewlines)
        if rest.isEmpty { return key == "todo" ? .hint : .none }
        return .add(rest)
    }

    /// amspara://capture?text=buy%20milk — everything but letters, digits and - . _ ~ is made safe.
    public static func link(for words: String) -> String {
        let safe = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let text = words.addingPercentEncoding(withAllowedCharacters: safe) ?? ""
        return "amspara://capture?text=" + text
    }
}

// MARK: Timers kept over a quit (timers.json)

public struct SavedTimer: Codable, Equatable {
    public var id: String
    public var end: Date
    /// The length it was started with, in seconds.
    public var length: Int
    public init(id: String, end: Date, length: Int) { self.id = id; self.end = end; self.length = length }
}

public enum TimerKeeping {
    /// A timer that ended while the app was closed is still told about when it ended less than this long ago.
    public static let tellWithin: TimeInterval = 12 * 3600

    /// Which timers still run, which ended while the app was closed (tell the owner), and which ended long ago (drop).
    public static func restore(_ saved: [SavedTimer], now: Date) -> (running: [SavedTimer], ended: [SavedTimer], dropped: [SavedTimer]) {
        var running: [SavedTimer] = [], ended: [SavedTimer] = [], dropped: [SavedTimer] = []
        for t in saved {
            if t.end > now { running.append(t) }
            else if now.timeIntervalSince(t.end) < tellWithin { ended.append(t) }
            else { dropped.append(t) }
        }
        return (running, ended.sorted { $0.end < $1.end }, dropped)
    }

    /// "It ended at 14:05, while AMS Launch Mate was closed."
    public static func endedLine(_ end: Date, timeZone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB_POSIX")
        f.timeZone = timeZone
        f.dateFormat = "HH:mm"
        return "It ended at \(f.string(from: end)), while AMS Launch Mate was closed."
    }
}

// MARK: Quit an app from the bar ("quit safari")

public struct RunningApp: Equatable {
    public var bundleID: String
    public var name: String
    public init(bundleID: String, name: String) { self.bundleID = bundleID; self.name = name }
}

public enum QuitAsk {
    /// "quit" alone → every app (in the order given: most recently used first); "quit saf" → the apps whose name
    /// starts with it (or a later word of it does, or contains it). Never the apps in `exclude` (bundle ids).
    /// nil = the typed words are not a quit ask.
    public static func match(_ typed: String, running: [RunningApp], exclude: Set<String>) -> [RunningApp]? {
        let t = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        guard t == "quit" || t.hasPrefix("quit ") else { return nil }
        let q = t.dropFirst(4).trimmingCharacters(in: .whitespaces)
        let all = running.filter { !exclude.contains($0.bundleID) }
        guard !q.isEmpty else { return all }
        func rank(_ app: RunningApp) -> Int? {
            let n = Match.plain(app.name)
            if n.hasPrefix(q) { return 0 }
            if n.split(separator: " ").dropFirst().contains(where: { $0.hasPrefix(q) }) { return 1 }
            if n.contains(q) { return 2 }
            return nil
        }
        return all.enumerated().compactMap { i, a in rank(a).map { (r: $0, i: i, a: a) } }
            .sorted { ($0.r, $0.i) < ($1.r, $1.i) }.map(\.a)
    }
}

// MARK: Bluetooth lines ("connect airpods")

public struct BluetoothDevice: Equatable {
    public var address: String
    public var name: String
    public var connected: Bool
    public init(address: String, name: String, connected: Bool) { self.address = address; self.name = name; self.connected = connected }
    /// "Connect AirPods Pro" / "Disconnect AirPods Pro".
    public var title: String { (connected ? "Disconnect " : "Connect ") + name }
}

public enum BluetoothAsk {
    public enum Verb: Equatable { case connect, disconnect }

    /// "connect air" → (connect, "air"); "disconnect" → (disconnect, ""). nil = not a Bluetooth ask.
    public static func parse(_ typed: String) -> (verb: Verb, words: String)? {
        let t = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        let first = t.prefix { $0 != " " }
        guard first.count >= 4 else { return nil }
        let verb: Verb
        if "connect".hasPrefix(first) { verb = .connect } else if "disconnect".hasPrefix(first) { verb = .disconnect } else { return nil }
        return (verb, t.dropFirst(first.count).trimmingCharacters(in: .whitespaces))
    }

    /// The devices to list. A device is found when every typed word starts one of the words of its name.
    /// The ones that the typed verb fits (connect → not connected) come first, then the others.
    public static func lines(_ typed: String, devices: [BluetoothDevice]) -> [BluetoothDevice] {
        guard let ask = parse(typed) else { return [] }
        let words = ask.words.split(separator: " ").map(String.init)
        let found = devices.filter { d in
            let parts = Match.plain(d.name).split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "’" || $0 == "'" })
            return words.allSatisfy { w in parts.contains { $0.hasPrefix(w) } || Match.plain(d.name).hasPrefix(w) }
        }
        let fits = found.filter { $0.connected == (ask.verb == .disconnect) }
        return fits + found.filter { $0.connected != (ask.verb == .disconnect) }
    }
}

// MARK: Ejecting disks

public struct DiskVolume: Equatable {
    public var name: String
    public var path: String
    public var isInternal: Bool
    public var isEjectable: Bool
    public var isRemovable: Bool
    public init(name: String, path: String, isInternal: Bool, isEjectable: Bool, isRemovable: Bool) {
        self.name = name; self.path = path; self.isInternal = isInternal; self.isEjectable = isEjectable; self.isRemovable = isRemovable
    }
}

public enum DiskEject {
    /// External disks and disk images only; never the Mac's own disk, its system volumes or the Mac's hidden helper volumes.
    public static func shouldEject(_ v: DiskVolume) -> Bool {
        guard v.path.hasPrefix("/Volumes/"), v.path.count > "/Volumes/".count else { return false }
        if v.name.hasPrefix("com.apple.") || v.path.contains("/com.apple.") { return false }
        return v.isEjectable || v.isRemovable || !v.isInternal
    }

    /// What the bar says. `failed` = names that could not be ejected. ok false = amber.
    public static func message(ejected: Int, failed: [String]) -> (text: String, ok: Bool) {
        if let name = failed.first { return ("Could not eject \(name) — it is in use", false) }
        if ejected == 0 { return ("No disks to eject", true) }
        return ("Ejected \(ejected) disk\(ejected == 1 ? "" : "s")", true)
    }
}

// MARK: The new Mac command lines (ids "cmd2:…")

public enum MacCommand2: String, CaseIterable {
    case restart, shutdown, logout, eject, mute

    /// `muted`: the sound is off now (the one line "Mute" / "Unmute" follows it).
    public func candidate(muted: Bool = false) -> Candidate {
        switch self {
        case .restart:
            return Candidate(id: "cmd2:restart", kind: .command, title: "Restart the Mac", detail: "The Mac asks first, with a countdown",
                             also: ["restart", "reboot", "start again"])
        case .shutdown:
            return Candidate(id: "cmd2:shutdown", kind: .command, title: "Shut down the Mac", detail: "The Mac asks first, with a countdown",
                             also: ["shutdown", "shut down", "power off", "turn off", "switch off"])
        case .logout:
            return Candidate(id: "cmd2:logout", kind: .command, title: "Log out", detail: "The Mac asks first",
                             also: ["logout", "log off", "sign out"])
        case .eject:
            return Candidate(id: "cmd2:eject", kind: .command, title: "Eject all disks", detail: "External disks and disk images",
                             also: ["eject", "unmount", "disk", "disks", "usb", "drive", "stick"])
        case .mute:
            return Candidate(id: "cmd2:mute", kind: .command, title: muted ? "Unmute" : "Mute",
                             detail: muted ? "The sound is off now" : "Switches the sound off",
                             also: ["mute", "unmute", "sound", "volume", "silence", "audio", "quiet"])
        }
    }

    public var symbol: String {
        switch self {
        case .restart: return "arrow.clockwise"
        case .shutdown: return "power"
        case .logout: return "rectangle.portrait.and.arrow.right"
        case .eject: return "eject"
        case .mute: return "speaker.slash"
        }
    }
}
