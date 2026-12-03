import AppKit
import LaunchCore

/// The app's own health notes (0.10): a log file, a mark that tells whether the last run ended cleanly,
/// and the count of listener restarts behind the warning in the bar.
enum HealthLog {
    private static var file: URL { AppModel.dataFolder.appendingPathComponent("health.log") }
    private static var flag: URL { AppModel.dataFolder.appendingPathComponent("running.flag") }
    private static let restartsKey = "listenerRestarts"
    private static let queue = DispatchQueue(label: "health.log")

    static var path: String { file.path }

    static func write(_ text: String) {
        let line = HealthRule.line(text, at: Date()) + "\n"
        queue.sync {
            try? FileManager.default.createDirectory(at: AppModel.dataFolder, withIntermediateDirectories: true)
            if let handle = try? FileHandle(forWritingTo: file) {
                handle.seekToEndOfFile(); handle.write(Data(line.utf8)); try? handle.close()
            } else {
                try? Data(line.utf8).write(to: file, options: .atomic)
            }
            // Kept short: about once in a hundred writes the oldest lines go.
            if Int.random(in: 0..<100) == 0, let old = try? String(contentsOf: file, encoding: .utf8) {
                try? HealthRule.trimmed(old).write(to: file, atomically: true, encoding: .utf8)
            }
        }
    }

    static func tail(_ count: Int = 12) -> [String] {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [] }
        return Array(text.split(separator: "\n").suffix(count).map(String.init))
    }

    // MARK: A clean end or not

    /// Call at start: true when the last run did not end cleanly (the mark was still there).
    @discardableResult
    static func starting() -> Bool {
        // The mark holds the process number of the run that wrote it: if that run is still alive (a copy
        // opened by hand next to the keeper's copy) it is not a crash.
        let owner = (try? String(contentsOf: flag, encoding: .utf8)).flatMap { Int32($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        let unclean = owner.map { $0 != getpid() && kill($0, 0) != 0 } ?? false
        if unclean { write("The last run ended unexpectedly (crash, kill or power loss)") }
        write("Started \(Guide.version) (\(Guide.build))")
        try? FileManager.default.createDirectory(at: AppModel.dataFolder, withIntermediateDirectories: true)
        try? Data("\(getpid())".utf8).write(to: flag)
        installCrashNotes()
        return unclean
    }

    static func endingCleanly() {
        write("Quit normally")
        // Only the run that owns the mark removes it (a copy that gave way to the keeper's copy leaves it).
        let owner = (try? String(contentsOf: flag, encoding: .utf8)).flatMap { Int32($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        if owner == getpid() { try? FileManager.default.removeItem(at: flag) }
    }

    /// A crash leaves a line behind (the mark stays, so the next start also says "ended unexpectedly").
    private static func installCrashNotes() {
        NSSetUncaughtExceptionHandler { exception in
            HealthLog.write("CRASH: uncaught exception \(exception.name.rawValue): \(exception.reason ?? "")")
        }
        for sig in [SIGSEGV, SIGABRT, SIGILL, SIGBUS, SIGTRAP] {
            signal(sig) { number in
                // Only simple calls are safe here: one line by write(2), then the Mac's own handling.
                let text = "CRASH: signal \(number)\n"
                let fd = open(HealthLog.path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
                if fd >= 0 { _ = text.withCString { Darwin.write(fd, $0, strlen($0)) }; close(fd) }
                signal(number, SIG_DFL); raise(number)
            }
        }
    }

    // MARK: Listener restarts

    static var restarts: [Double] {
        get { UserDefaults.standard.array(forKey: restartsKey) as? [Double] ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: restartsKey) }
    }

    /// A listener had to be switched on again or made anew. Returns true when that is now too often.
    @discardableResult
    static func listenerRestarted(_ name: String) -> Bool {
        let now = Date().timeIntervalSince1970
        write("\(name) was switched off by the Mac and is running again")
        restarts = HealthRule.recent(restarts, now: now) + [now]
        return HealthRule.shouldWarn(restarts: restarts, now: now)
    }

    static func warning(now: Double = Date().timeIntervalSince1970) -> Bool {
        HealthRule.shouldWarn(restarts: restarts, now: now)
    }

    static func clearWarning() { restarts = []; write("Warning cleared by the owner") }
}
