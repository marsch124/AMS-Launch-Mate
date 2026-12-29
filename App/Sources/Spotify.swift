import AppKit

/// 0.42: a focus plan's music. Spotify plays the plan's playlist when the plan starts and pauses when it ends or is stopped.
/// osascript runs on a serial queue (never on the main thread); the Mac asks once whether Launch Mate may control Spotify.
/// `wanted` and the flag are touched on the main thread only.
enum Spotify {
    static let bundleID = "com.spotify.client"
    private static let queue = DispatchQueue(label: "spotify")
    /// The music the running plan wants now; nil = none (stopped, ended, or a plan without music).
    private static var wanted: String?
    /// Music this app started for a plan — so it pauses only what it started (kept over a quit).
    private static var startedByPlan: Bool {
        get { UserDefaults.standard.bool(forKey: "planMusicOn") }
        set { UserDefaults.standard.set(newValue, forKey: "planMusicOn") }
    }
    /// 0.43: paused for a break step by the plan (kept over a quit); `unhush` plays on.
    private static var hushed: Bool {
        get { UserDefaults.standard.bool(forKey: "planMusicHushed") }
        set { UserDefaults.standard.set(newValue, forKey: "planMusicHushed") }
    }
    /// Each problem is shown once per run of the app, so a missing Spotify does not nag at every start.
    private static var told = Set<String>()

    static var isInstalled: Bool { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil }
    static var isRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty }

    /// Plays `uri` (spotify:playlist:…). `report` gets a sentence when it did not work (main thread, once per problem).
    static func play(_ uri: String, report: @escaping (String) -> Void) {
        guard !uri.isEmpty, !AppModel.isDemo else { return }   // a test copy never plays his music
        guard isInstalled else { tell("Music: Spotify is not on this Mac", report); return }
        wanted = uri
        hushed = false
        wantQuiet = false
        startedByPlan = true   // from now on the music is the plan's: Stop pauses it, also while Spotify is still starting
        starting = true
        playAsk += 1
        let mine = playAsk   // a newer play keeps its own "starting"
        queue.async {
            guard stillWanted(uri) else { DispatchQueue.main.async { if playAsk == mine { starting = false } }; return }   // stopped before its turn came
            if !isRunning {
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                    let cfg = NSWorkspace.OpenConfiguration(); cfg.activates = false
                    NSWorkspace.shared.openApplication(at: url, configuration: cfg) { _, _ in }
                }
                for _ in 0..<40 where !isRunning { Thread.sleep(forTimeInterval: 0.25) }   // up to 10 s
                Thread.sleep(forTimeInterval: 2.5)   // Spotify takes a moment before it listens
            }
            var error: String?
            for attempt in 0..<3 {   // a Spotify that just opened may need a few seconds more
                guard stillWanted(uri) else { DispatchQueue.main.async { if playAsk == mine { starting = false } }; return }
                error = run("tell application id \"\(bundleID)\" to play track \"\(uri)\"")
                if error == nil || isRefusal(error!) { break }
                if attempt < 2 { Thread.sleep(forTimeInterval: 3) }
            }
            let failed = error
            DispatchQueue.main.async {
                if playAsk == mine { starting = false }
                if wanted != uri {   // stopped while it was starting: take the music away again
                    // 0.50: not when another plan's playlist is wanted by now — this pause would land behind its play.
                    if failed == nil, isRunning, wanted == nil { queue.async { _ = run("tell application id \"\(bundleID)\" to pause") } }
                    return
                }
                if failed == nil, hushed, isRunning {   // a break began while Spotify was starting
                    queue.async { _ = run("tell application id \"\(bundleID)\" to pause") }
                }
                guard let failed else { return }
                // A plan before this one may still be playing its music: pause it, then the plan runs without music.
                if isRunning { queue.async { _ = run("tell application id \"\(bundleID)\" to pause") } }
                startedByPlan = false
                tell(isRefusal(failed)
                     ? "Music: Launch Mate may not control Spotify — System Settings › Privacy & Security › Automation"
                     : "Music: Spotify did not start the playlist", report)
            }
        }
    }

    /// Pauses Spotify, only if this app started the music for the plan.
    /// 0.43: a break step begins: pause the plan's music (only music it started).
    static func hush() {
        guard startedByPlan, !hushed else { return }
        hushed = true
        guard isRunning else { return }
        queue.async { _ = run("tell application id \"\(bundleID)\" to pause") }
    }
    /// 0.50: Pause the plan: its music pauses only if it plays right now — music he paused himself stays paused
    /// when the plan goes on. (A break keeps `hush()`, as before.) While Spotify is still starting the plan's
    /// playlist, the pause is noted and `play` takes the music away when it arrives.
    static func hushIfPlaying() {
        guard startedByPlan, !hushed else { return }
        wantQuiet = true
        if starting { hushed = true; return }
        guard isRunning else { return }
        queue.async {
            let wasPlaying = run("tell application id \"\(bundleID)\"\nif player state is playing then\npause\nelse\nerror \"not playing\"\nend if\nend tell") == nil
            DispatchQueue.main.async {
                guard wasPlaying, startedByPlan else { return }
                if wantQuiet { hushed = true }   // still paused (or paused again): the music is the plan's to bring back
                else if isRunning { queue.async { _ = run("tell application id \"\(bundleID)\" to play") } }   // Go on came first
            }
        }
    }
    /// 0.50: true between Pause and Go on / Stop (main thread only) — the answer to a pause that was asked decides by it.
    private static var wantQuiet = false
    /// 0.50: true while `play` is still opening Spotify and starting the playlist.
    private static var starting = false
    private static var playAsk = 0
    /// 0.50: the plan's music was paused by the plan, and Spotify has been closed since: Go on starts the playlist anew.
    static var hushedButGone: Bool { startedByPlan && hushed && !isRunning && !starting }

    /// 0.43: the break is over: the plan's music plays on where it stopped.
    static func unhush() {
        wantQuiet = false
        guard hushed else { return }
        hushed = false
        guard startedByPlan, isRunning else { return }
        queue.async { _ = run("tell application id \"\(bundleID)\" to play") }
    }

    static func pauseIfStartedByPlan() {
        wantQuiet = false
        hushed = false
        wanted = nil
        guard startedByPlan else { return }
        startedByPlan = false
        guard isRunning else { return }
        queue.async { _ = run("tell application id \"\(bundleID)\" to pause") }
    }

    /// The plan ended long ago (app closed): the music may be his own by now — never pause, just forget.
    static func forget() { wantQuiet = false; wanted = nil; startedByPlan = false; hushed = false }

    private static func stillWanted(_ uri: String) -> Bool { DispatchQueue.main.sync { wanted == uri } }
    private static func isRefusal(_ error: String) -> Bool {
        error.contains("-1743") || error.contains("-1744") || error.lowercased().contains("not allowed") || error.lowercased().contains("not authori")
    }
    private static func tell(_ why: String, _ report: (String) -> Void) {
        guard !told.contains(why) else { return }
        told.insert(why)
        report(why)
    }

    /// nil = fine, else the error text. Gives up after 60 s (the Mac's first "may control Spotify?" question waits for him).
    private static func run(_ script: String) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", script]
        let err = Pipe()
        p.standardError = err
        p.standardOutput = FileHandle.nullDevice
        do { try p.run() } catch { return error.localizedDescription }
        let deadline = Date().addingTimeInterval(60)
        while p.isRunning && Date() < deadline { Thread.sleep(forTimeInterval: 0.1) }
        if p.isRunning { p.terminate(); return "timed out" }
        if p.terminationStatus == 0 { return nil }
        return String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "error"
    }
}
