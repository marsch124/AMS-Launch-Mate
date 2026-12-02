import Foundation

/// Keeps the user's things in one folder: the file, a safety copy of it before the last change,
/// and one dated copy per day (the file before that day's first change) for 30 days.
public struct LibraryStore {
    public static let keepDays = 30

    public let folder: URL
    public init(folder: URL) { self.folder = folder }

    public var file: URL { folder.appendingPathComponent("launch-mate.json") }
    public var backup: URL { folder.appendingPathComponent("launch-mate-safety-copy.json") }
    public var copies: URL { folder.appendingPathComponent("Safety copies", isDirectory: true) }
    public var usesFile: URL { folder.appendingPathComponent("picks.json") }

    /// Where a loaded library came from.
    public enum Source: Equatable { case file, safetyCopy, dailyCopy(String), nothing }

    public struct Loaded {
        /// nil = no good file anywhere (a first start).
        public let library: Library?
        public let source: Source
        /// A file that could not be used and was put aside, never overwritten.
        public let setAside: URL?
    }

    public enum SaveError: Error, Equatable { case emptyOverGoodFile }

    private var fm: FileManager { .default }

    /// A file that can be read and has at least one group. The app only ever hides things,
    /// so a real file is never without groups: "no groups at all" means a damaged file.
    static func good(_ url: URL) -> Library? {
        guard let data = try? Data(contentsOf: url),
              let lib = try? Library.decode(data), !lib.groups.isEmpty else { return nil }
        return lib
    }

    /// The dated copies' file names, newest first.
    public func dailyCopyNames() -> [String] {
        ((try? fm.contentsOfDirectory(atPath: copies.path)) ?? [])
            .filter { $0.hasPrefix("launch-mate-") && $0.hasSuffix(".json") }
            .sorted(by: >)
    }

    public func load(now: Date = Date()) -> Loaded {
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        if let lib = Self.good(file) { return Loaded(library: lib, source: .file, setAside: nil) }
        var aside: URL?
        if fm.fileExists(atPath: file.path) {
            let to = folder.appendingPathComponent("unreadable-\(Int(now.timeIntervalSince1970)).json")
            if (try? fm.moveItem(at: file, to: to)) != nil { aside = to }
        }
        if let lib = Self.good(backup) { return Loaded(library: lib, source: .safetyCopy, setAside: aside) }
        for name in dailyCopyNames() {
            if let lib = Self.good(copies.appendingPathComponent(name)) {
                let day = String(name.dropFirst("launch-mate-".count).dropLast(".json".count))
                return Loaded(library: lib, source: .dailyCopy(day), setAside: aside)
            }
        }
        return Loaded(library: nil, source: .nothing, setAside: aside)
    }

    /// Writes the file. Before that, a good file is copied to the safety copy and, once per day,
    /// to a dated copy. A library without groups never replaces a good one.
    public func save(_ lib: Library, now: Date = Date(), calendar: Calendar = .current) throws {
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try lib.encoded()
        if Self.good(file) != nil {
            if lib.groups.isEmpty { throw SaveError.emptyOverGoodFile }
            try? fm.createDirectory(at: copies, withIntermediateDirectories: true)
            let today = copies.appendingPathComponent(Self.copyName(now, calendar: calendar))
            if !fm.fileExists(atPath: today.path) {
                try? fm.copyItem(at: file, to: today)
                for old in Self.namesToDelete(dailyCopyNames()) {
                    try? fm.removeItem(at: copies.appendingPathComponent(old))
                }
            }
            try? fm.removeItem(at: backup)
            try? fm.copyItem(at: file, to: backup)
        }
        try data.write(to: file, options: .atomic)
    }

    /// "launch-mate-2026-12-02.json"
    public static func copyName(_ day: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "launch-mate-%04d-%02d-%02d.json", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// "before-bringing-over-2026-12-02-075310.json" — the file as it was before a bring-over from Alfred.
    /// Not a "launch-mate-…" name on purpose: the 30-day clearing and the automatic recovery never touch it.
    public static func beforeName(_ now: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
        return String(format: "before-bringing-over-%04d-%02d-%02d-%02d%02d%02d.json",
                      c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }

    /// Writes the library as it is now into "Safety copies" under a "before" name. Returns that file.
    @discardableResult
    public func keepBefore(_ current: Library, now: Date = Date(), calendar: Calendar = .current) throws -> URL {
        try fm.createDirectory(at: copies, withIntermediateDirectories: true)
        let before = copies.appendingPathComponent(Self.beforeName(now, calendar: calendar))
        try current.encoded().write(to: before, options: .atomic)
        return before
    }

    /// The dated copies beyond the newest 30.
    public static func namesToDelete(_ names: [String], keep: Int = keepDays) -> [String] {
        Array(names.sorted(by: >).dropFirst(keep))
    }

    // MARK: What was picked in the bar (kept apart: it changes with every pick and may be lost without harm)

    public func loadUses() -> Uses {
        guard let data = try? Data(contentsOf: usesFile) else { return Uses() }
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return (try? d.decode(Uses.self, from: data)) ?? Uses()
    }

    public func saveUses(_ uses: Uses) {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        guard let data = try? e.encode(uses) else { return }
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: usesFile, options: .atomic)
    }
}

/// Only one copy of the app runs: the one that started first stays.
public enum OneCopy {
    public struct Copy: Equatable {
        public let started: Double
        public let pid: Int32
        public init(started: Double, pid: Int32) { self.started = started; self.pid = pid }
    }

    /// The copies that started before `me`. Same start time: the smaller process number counts as earlier.
    public static func earlier(than me: Copy, among others: [Copy]) -> [Copy] {
        others.filter { $0.started < me.started || ($0.started == me.started && $0.pid < me.pid) }
    }
}

/// The keeper: a second start order with the Mac, apart from the Mac's own login list. It opens the app at
/// every login and opens it again when it stops unexpectedly.
public enum Keeper {
    public static let label = "com.schabbauer.AMSLaunchMate.keeper"
    /// How a copy knows the keeper opened it.
    public static let argument = "--keeper"
    /// For checks: a copy opened with this never hands itself over to the keeper.
    public static let plainArgument = "--plain"

    /// The start order as the Mac wants it written down.
    public static func plist(executable: String, bundleID: String) -> [String: Any] {
        [
            "Label": label,
            "ProgramArguments": [executable, argument],
            "RunAtLoad": true,
            // Opened again after an unexpected stop, but not after Quit (a clean end).
            "KeepAlive": ["SuccessfulExit": false],
            "ProcessType": "Interactive",
            "LimitLoadToSessionType": "Aqua",
            "AssociatedBundleIdentifiers": [bundleID],
        ]
    }

    /// A copy opened by hand (or by the Mac's login list) gives way to the keeper, so the app is always looked
    /// after — but only while "Open at login" is on and the app sits in an Applications folder.
    public static func handsOver(wanted: Bool, openedByKeeper: Bool, plain: Bool, inApplications: Bool) -> Bool {
        wanted && !openedByKeeper && !plain && inApplications
    }
}
