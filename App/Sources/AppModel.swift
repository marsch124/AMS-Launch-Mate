import SwiftUI
import AppKit
import LaunchCore

/// The app's Link is a link in the user's list (SwiftUI has a Link of its own).
typealias Link = LaunchCore.Link

/// The three looks of the bar (Settings › The bar).
enum BarLook: String, CaseIterable, Identifiable {
    case slim, groups, preview
    var id: String { rawValue }
    var title: String {
        switch self {
        case .slim: return "Slim list"
        case .groups: return "Coloured groups"
        case .preview: return "List with a preview"
        }
    }
    var symbol: String {
        switch self {
        case .slim: return "list.bullet"
        case .groups: return "paintpalette"
        case .preview: return "sidebar.right"
        }
    }
}

/// One app found on the Mac.
struct AppEntry: Identifiable, Equatable {
    let path: String
    let name: String
    var id: String { path }
    var isOwn: Bool { name.hasPrefix("AMS ") }
    var key: String { "app:\(path)" }
}

/// Everything the windows show, and every change to the user's things.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()
    let translator = Translator()

    /// For checks and pictures: a folder of its own instead of the user's real things.
    /// 0.49.1: a Debug build (identity ending in ".check") is only ever a test copy. Started without its test folder
    /// it would work on the real snippets beside the real app (two key listeners), so it ends at once.
    nonisolated static func endStrayCheckCopy() {
        if Bundle.main.bundleIdentifier?.hasSuffix(".check") == true, testFolder == nil { exit(0) }
    }
    nonisolated static var testFolder: URL? {
        ProcessInfo.processInfo.environment["AMS_LAUNCH_FOLDER"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    }
    /// For pictures: invented snippets and links, and only Apple's own apps in the list.
    nonisolated static var isDemo: Bool { ProcessInfo.processInfo.environment["AMS_LAUNCH_DEMO"] == "1" }

    nonisolated static var dataFolder: URL {
        testFolder ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AMS Launch Mate", isDirectory: true)
    }

    let store: LibraryStore
    @Published private(set) var library: Library
    @Published private(set) var uses: Uses
    @Published private(set) var apps: [AppEntry] = []
    @Published private(set) var rates: [String: Double] = [:]
    /// "Could not save your things" — shown in red in the window and the menu until a save works again.
    @Published var saveProblem: String?
    /// An amber line after a start from a safety copy.
    @Published var notice: String?
    /// A key listener had to be restarted more than 3 times within a day (0.10).
    @Published var listenerWarning = HealthLog.warning()
    /// The last run did not end cleanly (shown on the Self-check page).
    @Published var lastRunUnclean = false
    @Published var look: BarLook {
        didSet { UserDefaults.standard.set(look.rawValue, forKey: "barLook") }
    }
    /// Battery levels, read each time the bar opens. nil = not read yet.
    @Published var batteries: [BatteryLevel]?
    private var readingBatteries = false
    /// The last speed test and when; `speedRunning` while one runs.
    @Published var speed: (result: SpeedResult, at: Date)?
    @Published var speedRunning = false
    /// Every speed test, newest first, kept on this Mac (speed-log.json) with the connection and your comment (0.17).
    /// Before 0.17: only the last 10, two numbers each (UserDefaults); those are brought over once.
    @Published var speedLog: [SpeedLogEntry] = {
        if let log = SpeedLogging.load() { return log }
        guard let data = UserDefaults.standard.data(forKey: "speedHistory"),
              let old = try? JSONDecoder().decode([SpeedRecord].self, from: data) else { return [] }
        return SpeedLog.migrated(from: old)
    }() {
        didSet { SpeedLogging.save(speedLog) }
    }
    @Published var lastExport: (at: Date, count: Int, url: URL)?
    @Published var exportProblem: String?
    func exportSpeedLog() {
        let r = SpeedLogging.export(speedLog)
        if let url = r.url { lastExport = (Date(), speedLog.count, url); exportProblem = nil } else { exportProblem = r.problem }
    }
    /// Names you gave to networks, by router address (UserDefaults speedPlaces); new tests on that router get the name.
    nonisolated static var speedPlaces: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: "speedPlaces") as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "speedPlaces") }
    }
    func setNote(place: String, comment: String, for id: String) {
        guard let i = speedLog.firstIndex(where: { $0.id == id }) else { return }
        speedLog[i].comment = comment
        let r = SpeedLog.setPlace(place, for: id, in: speedLog, map: Self.speedPlaces)
        Self.speedPlaces = r.map
        speedLog = r.log
    }
    /// The network lines (addresses, Wi-Fi, ping) and when they were read; read again when older than 30 seconds.
    @Published var network: (info: NetworkInfo, at: Date)?
    @Published var networkReading = false
    /// Running timers (0.5): when each ends. Kept only while the app runs.
    @Published var timers: [(id: String, end: Date)] = []
    /// 0.38: the timer plan that runs now (one at a time); nil = none. Kept in UserDefaults "planRun".
    @Published var planRun: PlanRun?
    /// 0.39: finished plans (plan-log.json, this Mac only), for "3 times this week".
    @Published var planLog: [PlanDone] = PlanKeeper.loadLog()
    func doneThisWeek(_ planID: String) -> Int { PlanLog.thisWeek(planLog, planID: planID, now: Date()) }
    func noteFinished(_ run: PlanRun, at: Date = Date()) {
        planLog = PlanLog.trimmed(planLog + [PlanDone(planID: run.planID, name: run.name, at: at)], now: Date())
        PlanKeeper.saveLog(planLog)
    }
    /// 0.40.1: his colours — a Focus block still in the 0.38 colours becomes Prepare pink, Work green, Pause blue,
    /// Clean up gold. Once; stamped now; a plan he recoloured himself is left alone.
    func moveFocusColoursOnce() {
        guard !Self.isDemo, !UserDefaults.standard.bool(forKey: "planColoursMoved"),
              var p = library.activePlans.first(where: { $0.id == "focus-block" }) else { return }
        UserDefaults.standard.set(true, forKey: "planColoursMoved")
        let starter = TimerPlan.starter().steps
        guard p.steps.map(\.name) == starter.map(\.name), p.steps.map(\.colour) == TimerPlan.oldStarterColours else { return }
        for i in p.steps.indices { p.steps[i].colour = starter[i].colour }
        save(plan: p)
    }
    /// 0.41: his pick "Focus timer" — the Hyper B key made as "Timer plans" gets the new name. Once; a name he gave it stays.
    func renameFocusKeyOnce() {
        guard !Self.isDemo, !UserDefaults.standard.bool(forKey: "planKeyRenamed41") else { return }
        guard let k = library.activeKeys.first(where: { $0.id == "key-focus-block" }) else { return }   // not there yet: next start
        UserDefaults.standard.set(true, forKey: "planKeyRenamed41")
        guard let name = TimerPlan.renamedKeyName(k.name) else { return }
        var n = k; n.name = name
        save(key: n)
    }
    /// 0.40: his wish — Hyper B opens the plan list to choose, it no longer starts Focus block. Once; stamped now.
    func movePlanKeyToChooserOnce() {
        guard !Self.isDemo, !UserDefaults.standard.bool(forKey: "planKeyChooser") else { return }
        guard let k = library.activeKeys.first(where: { $0.id == "key-focus-block" }) else { return }   // not there yet: next start
        UserDefaults.standard.set(true, forKey: "planKeyChooser")
        guard k.target == PlanLog.oldFocusLink else { return }   // he changed it himself: leave it
        var n = k; n.target = PlanLog.chooserLink
        if n.name == "Start Focus block" { n.name = "Focus timer" }   // a name he gave it stays
        save(key: n)
    }
    /// 0.39: a Focus block made by 0.38 gets the warning on both Pauses — once, and only if it is still the starter's steps.
    /// Stamped now (through save), so it wins over the 0.38 copy.
    func movePlanWarningsOnce() {
        guard !Self.isDemo, !UserDefaults.standard.bool(forKey: "planWarnMoved"),
              var p = library.activePlans.first(where: { $0.id == "focus-block" }) else { return }   // no plan yet: try next start
        UserDefaults.standard.set(true, forKey: "planWarnMoved")
        let starter = TimerPlan.starter().steps
        guard p.steps.map(\.name) == starter.map(\.name), p.steps.map(\.minutes) == starter.map(\.minutes),
              !p.steps.contains(where: \.warn) else { return }
        for i in p.steps.indices where starter[i].warn { p.steps[i].warn = true }
        save(plan: p)
    }
    /// 0.39: Hyper B starts Focus block — added once, only when B is free and no key starts that plan yet.
    func addFocusKeyOnce() {
        guard !Self.isDemo, !UserDefaults.standard.bool(forKey: "planKeyAdded"),
              library.activePlans.contains(where: { $0.id == "focus-block" }) else { return }
        UserDefaults.standard.set(true, forKey: "planKeyAdded")
        let target = PlanLog.chooserLink
        let taken = library.activeKeys.contains { $0.key == HotKey(keyCode: PlanLog.focusKeyCode, modifiers: PlanLog.hyper) }
        guard !taken, !library.keys.contains(where: { $0.id == "key-focus-block" || $0.target == target }) else { return }
        // Stamped 1970, like the first plan: never beats a key changed or removed on the other Mac.
        let k = OwnKey(id: "key-focus-block", kind: .web, target: target, name: "Focus timer",
                       key: HotKey(keyCode: PlanLog.focusKeyCode, modifiers: PlanLog.hyper), letter: "B",
                       changedAt: Date(timeIntervalSince1970: 0))
        library.keys.append(k)
        save()
        onLibraryChange?()
        cloud.changed()
    }
    /// Paired Bluetooth devices (0.19), read when "connect" or "disconnect" is typed. nil = not read yet.
    @Published var btDevices: [BluetoothDevice]?
    var btReading = false
    var btReadAt = Date.distantPast
    /// Another app (Alfred) took letters away right after a snippet: two apps expand the same keywords.
    @Published var alfredDoubles = UserDefaults.standard.bool(forKey: "alfredDoubles") {
        didSet { UserDefaults.standard.set(alfredDoubles, forKey: "alfredDoubles") }
    }
    /// The snippet picker's key is used by another app already.
    @Published var pickerKeyTaken = false
    @Published var launcherKeyTaken = false
    /// CleanShot X is on this Mac (its cleanshot:// links work).
    var hasCleanShot: Bool { NSWorkspace.shared.urlForApplication(toOpen: URL(string: "cleanshot://capture-area")!) != nil }

    /// The Mac's Apple Shortcuts, by name (read when the bar opens, at most once a minute).
    @Published private(set) var shortcuts: [String] = []
    private var shortcutsRead = Date.distantPast
    /// The keys of their own that another app took first (ids).
    @Published var keysTaken: Set<String> = []
    /// Caps Lock is the Hyper key (the user's wish) and what the Mac's key remapping really says.
    @Published var hyperOn = HyperSettings.isOn
    @Published var hyperState: HyperMapping.State = .off
    /// The Hyper key's watcher could not start (the Mac has not allowed "Type for you").
    @Published var hyperNeedsPermission = false

    /// Called after every change to the library (the key watcher learns the new keywords).
    var onLibraryChange: (() -> Void)?

    private var appsScanned = Date.distantPast

    /// Keeps the user's things in step with their other Mac (Settings › iCloud).
    private(set) lazy var cloud = CloudSync(model: self)
    /// File search in the bar.
    let files = FileSearch()
    /// Several files collected in the bar.
    @Published var collection = FileCollection()

    private init() {
        store = LibraryStore(folder: AppModel.dataFolder)
        let loaded = store.load()
        var lib = loaded.library
        if lib == nil { lib = AppModel.isDemo ? Demo.library() : Library.starter() }
        lib!.format = max(lib!.format, Library.currentFormat)
        if AppModel.isDemo, lib!.plans.isEmpty {   // 0.38: invented plans for pictures
            var a = TimerPlan.starter(); a.id = "focus-block"
            let b = TimerPlan(id: "demo-deep", name: "Deep work", steps: [.init(name: "Work", minutes: 50, colour: "green"),
                                                                          .init(name: "Walk", minutes: 10, colour: "green")])
            lib!.plans = [a, b]
        }
        library = lib!
        uses = AppModel.isDemo ? Demo.uses() : store.loadUses()
        look = BarLook(rawValue: UserDefaults.standard.string(forKey: "barLook") ?? "") ?? .groups
        switch loaded.source {
        case .safetyCopy: notice = "Your file could not be read. The safety copy from before the last change is in use."
        case .dailyCopy(let day): notice = "Your file could not be read. The copy from \(day) is in use."
        case .file, .nothing: break
        }
        if loaded.library == nil { save() }
        refreshApps(force: true)
        loadRates()
        DispatchQueue.main.async { [weak self] in self?.cloud.start() }
    }

    // MARK: Changing and saving

    /// Every change to the user's things goes through here: change, save, tell the key watcher.
    func change(_ edit: (inout Library) -> Void) {
        var copy = library
        edit(&copy)
        guard copy != library else { return }
        // Each changed thing carries the time of its change (to the thousandth of a second, as the file keeps it),
        // so the newer change wins when two Macs are joined.
        let now = Stamp.date(Stamp.text(Date())) ?? Date()
        library = copy.stamped(after: library, now: now)
        save()
        onLibraryChange?()
        cloud.changed()
    }

    /// The shared file brought changes from another Mac: take them, keep this Mac's copy up to date.
    func adopt(_ lib: Library) {
        guard lib != library else { return }
        library = lib
        save()
        onLibraryChange?()
    }

    private func save() {
        do {
            try store.save(library)
            saveProblem = nil
        } catch {
            saveProblem = "Could not save your things. Nothing is lost while the app stays open."
        }
    }

    /// Called now and then while a save problem shows.
    func retrySave() { if saveProblem != nil { save() } }

    nonisolated static let usesQueue = DispatchQueue(label: "uses", qos: .utility)   // one at a time, in order
    func notePick(_ key: String, typed: String = "") {
        uses.note(key, typed: typed)
        // 0.27.2: written in the background, so a key press never waits for the disk.
        if !AppModel.isDemo { let store = store, uses = uses; AppModel.usesQueue.async { store.saveUses(uses) } }
    }

    // MARK: Snippets, links, short names (nothing is deleted: Remove hides, Bring back shows again)

    func save(snippet: Snippet) {
        change { lib in
            if let i = lib.snippets.firstIndex(where: { $0.id == snippet.id }) { lib.snippets[i] = snippet }
            else { lib.snippets.append(snippet) }
        }
    }
    func save(group: SnippetGroup) {
        change { lib in
            if let i = lib.groups.firstIndex(where: { $0.id == group.id }) { lib.groups[i] = group }
            else { lib.groups.append(group) }
        }
    }
    func save(link: Link) {
        change { lib in
            if let i = lib.links.firstIndex(where: { $0.id == link.id }) { lib.links[i] = link }
            else { lib.links.append(link) }
        }
    }
    func save(shortName: ShortName) {
        change { lib in
            if let i = lib.shortNames.firstIndex(where: { $0.id == shortName.id }) { lib.shortNames[i] = shortName }
            else { lib.shortNames.append(shortName) }
        }
    }
    /// `removed` true = Remove (hidden, kept on the Removed page); false = Bring back.
    func setRemoved(_ removed: Bool, snippet id: String) {
        change { lib in if let i = lib.snippets.firstIndex(where: { $0.id == id }) { lib.snippets[i].removedAt = removed ? Date() : nil } }
    }
    func setRemoved(_ removed: Bool, group id: String) {
        change { lib in if let i = lib.groups.firstIndex(where: { $0.id == id }) { lib.groups[i].removedAt = removed ? Date() : nil } }
    }
    func setRemoved(_ removed: Bool, link id: String) {
        change { lib in if let i = lib.links.firstIndex(where: { $0.id == id }) { lib.links[i].removedAt = removed ? Date() : nil } }
    }
    func setRemoved(_ removed: Bool, shortName id: String) {
        change { lib in if let i = lib.shortNames.firstIndex(where: { $0.id == id }) { lib.shortNames[i].removedAt = removed ? Date() : nil } }
    }
    func save(search: WebSearch) {
        change { lib in
            if let i = lib.searches.firstIndex(where: { $0.id == search.id }) { lib.searches[i] = search }
            else { lib.searches.append(search) }
        }
    }
    func setRemoved(_ removed: Bool, search id: String) {
        change { lib in if let i = lib.searches.firstIndex(where: { $0.id == id }) { lib.searches[i].removedAt = removed ? Date() : nil } }
    }
    func save(desk: DeskSetup) {
        change { lib in
            if let i = lib.desks.firstIndex(where: { $0.id == desk.id }) { lib.desks[i] = desk }
            else { lib.desks.append(desk) }
        }
    }
    func setRemoved(_ removed: Bool, desk id: String) {
        change { lib in if let i = lib.desks.firstIndex(where: { $0.id == id }) { lib.desks[i].removedAt = removed ? Date() : nil } }
    }
    func desk(for line: Candidate) -> DeskSetup? {
        guard line.id.hasPrefix("desk:") else { return nil }
        let id = String(line.id.dropFirst(5))
        return library.activeDesks.first { $0.id == id }
    }
    // 0.38: timer plans
    func save(plan: TimerPlan) {
        change { lib in
            if let i = lib.plans.firstIndex(where: { $0.id == plan.id }) { lib.plans[i] = plan }
            else { lib.plans.append(plan) }
        }
    }
    /// 0.44: the ready-made steps as the list editor left them. Only what he changed against `original` (the list
    /// when the sheet opened) is written: taken out → removed, changed → replaced, new → added. A change another Mac
    /// synced in meanwhile stays.
    func save(stepChoices list: [StepChoice], from original: [StepChoice]) {
        change { lib in
            let keep = Set(list.map(\.id))
            for o in original where !keep.contains(o.id) {
                if let i = lib.stepChoices.firstIndex(where: { $0.id == o.id }) { lib.stepChoices[i].removedAt = Date() }
            }
            for c in list where original.first(where: { $0.id == c.id }) != c {
                if let i = lib.stepChoices.firstIndex(where: { $0.id == c.id }) {
                    var r = lib.stepChoices[i]; r.name = c.name; r.minutes = c.minutes; r.colour = c.colour; r.removedAt = nil
                    lib.stepChoices[i] = r
                } else { lib.stepChoices.append(c) }
            }
            // Keep the order he sees.
            let order = Dictionary(uniqueKeysWithValues: list.enumerated().map { ($1.id, $0) })
            lib.stepChoices.sort { (order[$0.id] ?? Int.max) < (order[$1.id] ?? Int.max) }
        }
    }
    func setRemoved(_ removed: Bool, plan id: String) {
        change { lib in if let i = lib.plans.firstIndex(where: { $0.id == id }) { lib.plans[i].removedAt = removed ? Date() : nil } }
    }
    func plan(for line: Candidate) -> TimerPlan? {
        guard line.id.hasPrefix("plan:") else { return nil }
        let id = String(line.id.dropFirst(5))
        return library.activePlans.first { $0.id == id }
    }
    /// The first plan ("Focus block") comes once, on a Mac that has never had any plan. Same id on every Mac.
    func addStarterPlanOnce() {
        guard !Self.isDemo, library.plans.isEmpty, !UserDefaults.standard.bool(forKey: "planStarterAdded") else { return }
        UserDefaults.standard.set(true, forKey: "planStarterAdded")
        // Stamped at 1970, not now: on a second Mac this default never beats a Focus block edited or removed on the first.
        var p = TimerPlan.starter(); p.id = "focus-block"; p.changedAt = Date(timeIntervalSince1970: 0)
        library.plans.append(p)
        save()
        onLibraryChange?()
        cloud.changed()
    }
    func save(key: OwnKey) {
        change { lib in
            if let i = lib.keys.firstIndex(where: { $0.id == key.id }) { lib.keys[i] = key }
            else { lib.keys.append(key) }
        }
    }
    func setRemoved(_ removed: Bool, key id: String) {
        change { lib in if let i = lib.keys.firstIndex(where: { $0.id == id }) { lib.keys[i].removedAt = removed ? Date() : nil } }
    }
    func setSnippetsOff(_ off: Bool, inApp bundleID: String) {
        change { lib in
            lib.offApps.removeAll { $0 == bundleID }
            if off { lib.offApps.append(bundleID) }
        }
    }

    /// Another snippet already uses what would be typed for this one (nil = free). Returns that snippet's name.
    func keywordTaken(by snippet: Snippet) -> String? {
        guard let typed = library.typedKeyword(of: snippet) else { return nil }
        return library.activeSnippets.first { $0.id != snippet.id && library.typedKeyword(of: $0) == typed }?.name
    }

    // MARK: Bringing things over from Alfred

    enum AlfredAnswer: Equatable { case notFound, couldNotSave, added(AlfredImport.Counts) }

    /// Where Alfred keeps its settings on this Mac; nil = not found. The Mac may ask for leave to look into
    /// the folder (it can sit in Dropbox), so this is only ever called away from the main thread.
    /// On a test folder the real Alfred is never touched: only a folder named in AMS_LAUNCH_ALFRED counts.
    nonisolated static func alfredFolder() -> URL? {
        var places: [String] = []
        if testFolder != nil {
            if let named = ProcessInfo.processInfo.environment["AMS_LAUNCH_ALFRED"] { places.append(named) }
        } else {
            if let sync = CFPreferencesCopyAppValue("syncfolder" as CFString, "com.runningwithcrayons.Alfred-Preferences" as CFString) as? String {
                places.append((sync as NSString).expandingTildeInPath + "/Alfred.alfredpreferences")
            }
            places.append(NSHomeDirectory() + "/Library/Application Support/Alfred/Alfred.alfredpreferences")
        }
        return places.first { FileManager.default.fileExists(atPath: $0) }.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private nonisolated static func readAlfred(includeEmoji: Bool) async -> AlfredImport.Found? {
        await Task.detached(priority: .userInitiated) {
            guard let folder = alfredFolder() else { return nil }
            return AlfredImport.read(preferences: folder, includeEmoji: includeEmoji)
        }.value
    }

    /// What a bring-over would add right now (nothing is changed). nil = Alfred's settings were not found.
    func alfredPreview(includeEmoji: Bool) async -> AlfredImport.Counts? {
        guard let found = await Self.readAlfred(includeEmoji: includeEmoji) else { return nil }
        return AlfredImport.merge(found, into: library).added
    }

    /// Adds what is not here yet. The file as it was is kept first under a "before" name; if that copy
    /// cannot be written, nothing is changed.
    func bringOverFromAlfred(includeEmoji: Bool) async -> AlfredAnswer {
        guard let found = await Self.readAlfred(includeEmoji: includeEmoji) else { return .notFound }
        let merged = AlfredImport.merge(found, into: library)
        guard merged.library != library else { return .added(merged.added) }
        guard (try? store.keepBefore(library)) != nil else { return .couldNotSave }
        change { $0 = merged.library }
        return .added(merged.added)
    }

    // MARK: The apps on this Mac

    func refreshApps(force: Bool = false) {
        guard force || Date().timeIntervalSince(appsScanned) > 60 else { return }
        appsScanned = Date()
        let demo = AppModel.isDemo
        Task.detached(priority: .userInitiated) {
            let found = AppIndex.scan(onlyApple: demo)
            await MainActor.run {
                if found != self.apps { self.apps = found }
                // A new "AMS …" app on this Mac gets its snippet by itself (group "AMS apps").
                if !demo { self.change { AMSApps.sync(&$0, appNames: found.map(\.name)) } }
            }
        }
    }

    // MARK: Apple Shortcuts

    func refreshShortcuts(force: Bool = false) {
        if AppModel.isDemo { shortcuts = ["Good night", "Log a glass of water", "Resize pictures", "Start a focus hour"]; return }
        guard force || Date().timeIntervalSince(shortcutsRead) > 60 else { return }
        shortcutsRead = Date()
        Task.detached(priority: .utility) {
            let found = ShortcutRunner.list()
            await MainActor.run { if found != self.shortcuts { self.shortcuts = found } }
        }
    }

    // MARK: Currency rates (the European Central Bank's public daily file; nothing about the user is sent)

    private var ratesFile: URL { store.folder.appendingPathComponent("rates.json") }

    private func loadRates() {
        if AppModel.isDemo { rates = Demo.rates; return }
        if let data = try? Data(contentsOf: ratesFile), let saved = try? JSONDecoder().decode([String: Double].self, from: data) {
            rates = saved
        }
        let age = (try? FileManager.default.attributesOfItem(atPath: ratesFile.path)[.modificationDate] as? Date)
            .map { Date().timeIntervalSince($0) } ?? .infinity
        guard age > 12 * 3600, AppModel.testFolder == nil,
              let url = URL(string: "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml") else { return }
        var request = URLRequest(url: url)
        request.setValue("launcher", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, _, _ in
            guard let data else { return }
            let fresh = Rates.parse(ecbXML: data)
            guard fresh.count > 5 else { return }
            Task { @MainActor in
                self.rates = fresh
                if let out = try? JSONEncoder().encode(fresh) { try? out.write(to: self.ratesFile, options: .atomic) }
            }
        }.resume()
    }

    // MARK: What the bar can show

    /// Every line the bar can find by name.
    var candidates: [Candidate] {
        var all: [Candidate] = []
        let short = Dictionary(library.activeShortNames.map { ($0.appPath, $0.short) }, uniquingKeysWith: { a, _ in a })
        all += apps.map { Candidate(id: $0.key, kind: .app, title: $0.name, detail: "",
                                    keyword: short[$0.path] ?? "", isOwn: $0.isOwn) }
        all += library.activeLinks.map { Candidate(id: "link:\($0.id)", kind: .link, title: $0.name, detail: $0.target, keyword: $0.keyword) }
        all += library.activeSnippets.map { s in
            Candidate(id: "snippet:\(s.id)", kind: .snippet, title: s.name,
                      detail: s.text.replacingOccurrences(of: "\n", with: " ⏎ "), keyword: library.typedKeyword(of: s) ?? "",
                      body: s.text)
        }
        all += Command.allCases.map(\.candidate)
        all += MacAction.all(cleanShot: cleanShotCached && showCleanShot).map { a -> Candidate in
            var c = a.candidate
            if let words = HandOverApp.warning(forActionID: a.id) { c.detail = words }
            return c
        }
        all += Commands2.candidates()
        all += library.activeDesks.map(\.candidate) + [DeskSetup.newLine]   // 0.29
        all += library.activePlans.map { p -> Candidate in   // 0.38; 0.39: how often this week
            var c = p.candidate
            let n = PlanLog.words(doneThisWeek(p.id))
            if !n.isEmpty { c.detail = "Done \(n) · " + c.detail }
            return c
        } + [TimerPlan.newLine]
        all += shortcuts.map(Shortcuts.candidate)
        return HiddenState.shared.filtered(all)
    }
    private lazy var cleanShotCached = hasCleanShot
    /// Settings › The bar: "Show the CleanShot X lines" (on unless switched off).
    var showCleanShot: Bool { (UserDefaults.standard.object(forKey: "showCleanShot") as? Bool) ?? true }

    func action(for candidate: Candidate) -> MacAction? {
        guard candidate.id.hasPrefix("action:") else { return nil }
        let id = String(candidate.id.dropFirst("action:".count))
        return MacAction.all(cleanShot: true).first { $0.id == id }
    }

    /// Reads the network lines in the background (when "ip", "wifi" or "ping" is typed).
    func readNetwork() {
        if let network, Date().timeIntervalSince(network.at) < 30 { return }
        guard !networkReading else { return }
        networkReading = true
        let demo = AppModel.isDemo
        Task.detached {
            let info = demo ? NetworkInfo(localIP: "192.168.1.23", publicIP: "203.0.113.7",
                                          wifi: ["Wi-Fi signal: Good (-58 dBm)", "Wi-Fi: 802.11ax · channel 36 (5GHz · 80MHz) · 866 Mbit/s"],
                                          pingMs: 14, pingReceived: 3, pingSent: 3) : NetworkReader.read()
            await MainActor.run { self.network = (info, Date()); self.networkReading = false }
        }
    }

    /// Reads the battery levels in the background (each time the bar opens).
    func readBatteries() {
        guard !AppModel.isDemo else {
            batteries = [BatteryLevel(device: "This Mac", level: "87 %"), BatteryLevel(device: "Magic Keyboard", level: "64 %"),
                         BatteryLevel(device: "AirPods Pro", level: "Case 70 % · L 95 % · R 92 %", kind: "Headphones"),
                         BatteryLevel(device: "Magic Mouse", level: "45 %"), BatteryLevel(device: "Desk Speaker", level: "", kind: "Loudspeaker")]
            return
        }
        // One reading at a time; what was read last stays on screen until the new one arrives.
        guard !readingBatteries else { return }
        readingBatteries = true
        Task.detached(priority: .utility) {
            let found = BatteryReader.read()
            await MainActor.run { self.batteries = found; self.readingBatteries = false }
        }
    }

    /// The lines for what is typed: a sum or conversion, a web address, a web search, battery levels and the
    /// speed test first, then the best names. `snippetsOnly`: the snippet picker.
    func results(for typed: String, snippetsOnly: Bool = false, lastFilesOf app: AppEntry? = nil) -> [Candidate] {
        if snippetsOnly { return snippetResults(for: typed) }
        if let app { return fileLines(files.answer(for: FileSearch.Ask(typed: typed, app: app.path)), empty: "No last files known for \(app.name)") }
        if let query = FileQuery.parse(typed) {
            if case .name("") = query { return [Candidate(id: "file:hint", kind: .file, title: "Type part of a file's name", detail: "Files and folders on this Mac")] }
            if case .inside("") = query { return [Candidate(id: "file:hint", kind: .file, title: "Type words that are inside the file", detail: "Files on this Mac")] }
            return fileLines(files.answer(for: FileSearch.Ask(typed: typed, app: nil)), empty: "No file found")
        }
        var lines: [Candidate] = []
        if typed.trimmingCharacters(in: .whitespaces).isEmpty, !collection.isEmpty {
            lines += FileCollection.Action.allCases.map {
                Candidate(id: "collect:\($0.rawValue)", kind: .file, title: $0.title(collection.count), detail: $0.detail)
            }
            // 0.19: "Send all 2 to the iPhone", after "Copy the … paths", before "Empty the collection".
            let folders = collection.paths.filter(HandOverApp.isFolder).count
            if HandOverApp.isInstalled, let send = SendToPhone.line(files: collection.count - folders, folders: folders) {
                lines.insert(Candidate(id: SendToPhone.allID, kind: .file, title: send.title, detail: send.detail), at: lines.count - 1)
            }
        }
        let translation = translator.lines(for: typed)   // placed after the ranked lines when any fit (0.19 review)
        if let answer = Calc.answer(typed, rates: rates) {
            lines.append(Candidate(id: "answer:\(answer.text)", kind: .answer, title: answer.text, detail: answer.detail))
        }
        if let url = WebAddress.url(from: typed) {
            lines.append(Candidate(id: "web:\(url)", kind: .link, title: "Open \(typed.trimmingCharacters(in: .whitespaces))", detail: url))
        }
        var hint: Candidate?
        if let hit = Searches.match(typed, in: library.searches) {
            if hit.words.isEmpty {
                hint = Candidate(id: "searchhint:\(hit.search.id)", kind: .link, title: "Search \(hit.search.name) for …",
                                 detail: "Type a space, then the words", keyword: hit.search.keyword)
            } else {
                lines.append(Candidate(id: "search:\(hit.search.id):\(hit.words)", kind: .link,
                                       title: "Search \(hit.search.name) for “\(hit.words)”", detail: hit.search.url(for: hit.words) ?? "",
                                       keyword: hit.search.keyword))
            }
        }
        if Batteries.asked(typed) {
            if let batteries {
                if batteries.isEmpty {
                    lines.append(Candidate(id: "battery:none", kind: .answer, title: "Nothing connected reports a battery right now"))
                }
                for b in batteries.prefix(14) {
                    lines.append(Candidate(id: "battery:\(b.device)", kind: .answer, title: b.title, detail: b.hasLevel ? "Battery" : "Connected"))
                }
            } else {
                lines.append(Candidate(id: "battery:reading", kind: .answer, title: "Reading battery levels…"))
            }
        }
        if let level = BrightnessAsk.level(from: typed) {   // 0.29: "bright 40"
            lines.append(Candidate(id: "bright:\(level)", kind: .answer, title: "Mac screen brightness \(level) %", detail: "↩ sets it"))
        } else if BrightnessAsk.asked(typed) {
            for level in [25, 50, 75, 100] {
                lines.append(Candidate(id: "bright:\(level)", kind: .answer, title: "Mac screen brightness \(level) %",
                                       detail: "Or type a number: bright 40"))
            }
        }
        if let secs = TimerAsk.seconds(from: typed) {
            lines.append(Candidate(id: "timer:start:\(secs)", kind: .answer, title: "Start a timer for \(TimerAsk.words(secs))", detail: "Timer"))
        }
        if TimerAsk.asked(typed) || TimerAsk.seconds(from: typed) != nil || typed.trimmingCharacters(in: .whitespaces).isEmpty {
            for t in timers where t.end > Date() {
                let left = Int(t.end.timeIntervalSinceNow.rounded(.up))
                lines.append(Candidate(id: "timer:stop:\(t.id)", kind: .answer,
                                       title: "Timer ends at \(t.end.formatted(date: .omitted, time: .shortened)) — \(TimerAsk.words(left)) left",
                                       detail: "↩ stops it"))
            }
            if timers.isEmpty, planRun == nil, TimerAsk.seconds(from: typed) == nil, !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                lines.append(Candidate(id: "timer:hint", kind: .answer, title: "Type timer 3 for a 3 minute timer", detail: "Timer"))
            }
        }
        // 0.38: the running plan — shown for "timer", "plan", "skip" and "stop".
        if let run = planRun, PlanAsk.asked(typed) || TimerAsk.asked(typed) {   // not on the empty bar: a stray Return must not skip
            let left = run.stepLeft(now: Date())   // 0.50: stands still while paused
            lines.append(Candidate(id: "plan:skip", kind: .answer,
                                   title: "\(run.name): \(run.stepLine) — \(run.isPaused ? "paused, " : "")\(TimerAsk.words(max(1, left))) left",
                                   detail: run.index + 1 < run.steps.count ? "↩ skips to \(run.steps[run.index + 1].name)" : "↩ ends the plan"))
            lines.append(Candidate(id: "plan:stop", kind: .answer, title: "Stop the plan \(run.name)", detail: "↩ stops it"))
        }
        if NetworkInfo.asked(typed) {
            DispatchQueue.main.async { self.readNetwork() }
            if let network {
                for l in network.info.lines {
                    lines.append(Candidate(id: "net:\(l.title)", kind: .answer, title: l.title, detail: l.detail))
                }
            }
            if networkReading || network == nil {
                lines.append(Candidate(id: "net:reading", kind: .answer, title: "Looking at the network…", detail: "About 10 seconds"))
            }
        }
        lines += commands2Lines(for: typed)
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        if q.count >= 3, "speed".hasPrefix(q) || "internet".hasPrefix(q) {
            if speedRunning {
                lines.append(Candidate(id: "speed:running", kind: .answer, title: "Testing… about 20 seconds", detail: "Internet speed"))
            } else if let speed {
                let at = speed.at.formatted(date: .omitted, time: .shortened)
                for l in speed.result.lines {
                    let verdict = l.hasPrefix("Download") ? SpeedVerdict.download(speed.result.downMbit).level.word
                        : l.hasPrefix("Upload") ? SpeedVerdict.upload(speed.result.upMbit).level.word : nil
                    lines.append(Candidate(id: "speed:\(l)", kind: .answer, title: l,
                                           detail: (verdict.map { $0 + " · " } ?? "") + "Speed test at \(at)"))
                }
            }
        }
        var ranked = Ranking.results(typed: typed, candidates: candidates, uses: uses, limit: max(1, AppModel.maxLines - lines.count - translation.count - (hint == nil ? 0 : 1)))
        if ReceivedAsk.asked(typed), !AppModel.isDemo {
            ranked = ReceivedAsk.merge(typed: typed, ranked: ranked, received: HandOverApp.receivedLines(limit: AppModel.maxLines), uses: uses)
        }
        if !AppModel.isDemo, let words = ShotAsk.search(typed) {
            // 0.22: "hist mail" — screenshots with these words in the picture come first; "none" / "reading" stand last.
            let shots = HandOverApp.shotSearchLines(words: words, limit: AppModel.maxLines)
            ranked = shots.contains { $0.kind == .file } ? shots + ranked : ranked + shots
        } else if ShotAsk.asked(typed), !AppModel.isDemo {
            ranked = ShotAsk.merge(typed: typed, ranked: ranked, shots: HandOverApp.shotLines(limit: AppModel.maxLines), uses: uses)
        }
        if ranked.isEmpty { lines += translation }
        lines += ranked
        if !ranked.isEmpty { lines += translation }
        if let hint { lines.append(hint) }
        return Array(lines.prefix(AppModel.maxLines))
    }

    /// How many lines the bar lists; the list scrolls after about nine.
    static let maxLines = 40

    /// The snippet picker: only snippets; nothing typed = most picked first, then by name.
    private func snippetResults(for typed: String) -> [Candidate] {
        let all = candidates.filter { $0.kind == .snippet }
        if typed.trimmingCharacters(in: .whitespaces).isEmpty {
            let picked = Ranking.results(typed: "", candidates: all, uses: uses, limit: AppModel.maxLines)
            let rest = all.filter { c in !picked.contains { $0.id == c.id } }
                .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            return Array((picked + rest).prefix(AppModel.maxLines))
        }
        return Ranking.results(typed: typed, candidates: all, uses: uses, limit: AppModel.maxLines)
    }

    private func fileLines(_ hits: [FileHit]?, empty: String) -> [Candidate] {
        guard let hits else { return [Candidate(id: "file:searching", kind: .file, title: "Searching…")] }
        if hits.isEmpty { return [Candidate(id: "file:none", kind: .file, title: empty)] }
        let home = AppModel.isDemo ? "/Users/alex" : NSHomeDirectory()
        return hits.map {
            Candidate(id: "file:\($0.path)", kind: .file, title: $0.name,
                      detail: FilePlace.friendly(FilePlace.folder(of: $0.path, home: home)))
        }
    }

    /// The file or folder of a line; nil for the lines that are only words ("Searching…").
    func filePath(for candidate: Candidate) -> String? {
        candidate.id.hasPrefix("file:/") ? String(candidate.id.dropFirst("file:".count)) : nil
    }
    func isFolder(_ candidate: Candidate) -> Bool {
        guard let path = filePath(for: candidate) else { return false }
        return files.isFolder(path)
    }

    func app(for candidate: Candidate) -> AppEntry? { apps.first { $0.key == candidate.id } }
    func link(for candidate: Candidate) -> Link? { library.links.first { "link:\($0.id)" == candidate.id } }
    func snippet(for candidate: Candidate) -> Snippet? { library.snippets.first { "snippet:\($0.id)" == candidate.id } }
}

/// Finds the apps on the Mac.
enum AppIndex {
    static func scan(onlyApple: Bool) -> [AppEntry] {
        let fm = FileManager.default
        var folders = ["/System/Applications", "/System/Applications/Utilities"]
        if !onlyApple {
            folders += ["/Applications", "/Applications/Utilities", NSHomeDirectory() + "/Applications",
                        "/System/Library/CoreServices/Applications"]
        }
        var found: [String: AppEntry] = [:]
        func add(_ path: String) {
            let name = fm.displayName(atPath: path).replacingOccurrences(of: ".app", with: "")
            if found[path] == nil { found[path] = AppEntry(path: path, name: name) }
        }
        for folder in folders {
            for item in (try? fm.contentsOfDirectory(atPath: folder)) ?? [] where !item.hasPrefix(".") {
                let path = folder + "/" + item
                if item.hasSuffix(".app") { add(path); continue }
                // One level down (a folder of apps), but never into another app.
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { continue }
                for inner in (try? fm.contentsOfDirectory(atPath: path)) ?? [] where inner.hasSuffix(".app") {
                    add(path + "/" + inner)
                }
            }
        }
        if !onlyApple { add("/System/Library/CoreServices/Finder.app") }
        return found.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
