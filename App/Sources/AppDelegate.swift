import SwiftUI
import AppKit
import Carbon.HIToolbox
import ServiceManagement
import LaunchCore

@main
struct AMSLaunchMateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    init() { AppModel.endStrayCheckCopy() }
    var body: some Scene { Settings { EmptyView() } }
}

/// "Open at login", with the keeper that opens the app again when it stops unexpectedly.
enum LoginItem {
    static var isOn: Bool { KeeperJob.wanted }
    static func set(_ on: Bool) {
        // A test copy never touches the Mac's login list.
        guard AppModel.testFolder == nil else { return }
        if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
        UserDefaults.standard.set(on, forKey: KeeperJob.wantedKey)
        if on { KeeperJob.writeFile() } else { KeeperJob.remove() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static private(set) var shared: AppDelegate!
    let model = AppModel.shared
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var closeKey: Any?
    private var stopSignal: DispatchSourceSignal?
    private var bar: BarController!
    private let fillIn = FillInController()
    private let tap = KeyTap()
    private var watch: Timer?
    private var guardTimer: Timer?
    private let timerDone = TimerDoneWindow()
    private let stepSplash = StepSplash()   // 0.48
    private var countdown: Timer?
    private var shaker: Timer?
    private var timerLengths: [String: Int] = [:]
    private var timerText = ""                       // 0.25: the yellow digits now shown
    private var sparkleAt = Date.distantFuture       // 0.25: when the next sparkle starts
    private var sparkleGlow: CGFloat = 0, sparkleSize: CGFloat = 8, sparkleColour = NSColor.systemOrange
    private var timerTitle = NSAttributedString()      // 0.27: the digits, drawn into the menu bar picture
    private var aboveAt = Date.distantFuture, aboveX: CGFloat = 0.5, aboveGlow: CGFloat = 0   // 0.27: star above the digits
    private var askedForTyping = false
    private let pickerKey = GlobalKey(number: 1)
    private let launcherKey = GlobalKey(number: 2)
    private let hyperTap = HyperTap()
    private lazy var ownKeys = OwnKeyCenter(model: model)
    private lazy var card = CardController(model: model)

    override init() { super.init(); AppDelegate.shared = self }

    func applicationDidFinishLaunching(_ note: Notification) {
        let testing = AppModel.testFolder != nil
        // 0.19.1: ⌘W closes the app's own windows (Settings, Speed) by the app itself — a menu-bar
        // app must not lean on the Mac's standard menu for it. Sheets, panels and the bar are left alone.
        closeKey = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            // 0.20: in Settings, Esc closes the window (not while a key is recorded or a sheet is open)
            // and ⌘F goes to "Search all snippets".
            if let w = event.window, let self, w === self.settingsWindow, w.attachedSheet == nil {
                if event.keyCode == UInt16(kVK_Escape), mods.isEmpty, !AppDelegate.recordingKey {
                    w.performClose(nil); return nil
                }
                // 0.32: N (when no text box is being typed in) or ⌘N = the page's own New button.
                if event.keyCode == UInt16(kVK_ANSI_N), !AppDelegate.recordingKey,
                   mods == .command || (mods.isEmpty && !(w.firstResponder is NSText)) {
                    NotificationCenter.default.post(name: Notification.Name("newItem"), object: nil)
                    return nil
                }
                if event.keyCode == UInt16(kVK_ANSI_F), mods == .command, !AppDelegate.recordingKey {
                    self.openSettings(page: "snippets")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        NotificationCenter.default.post(name: Notification.Name("focusSearch"), object: nil)
                    }
                    return nil
                }
                // 0.42: keys on every list. ⌃1…⌃9 open pages; with no text box in focus ⌘1…⌘9 and ⌥A…⌥Z
                // go to the page (its rows, or pages where there is no list). In a text box ⌘1…⌘9 keep
                // their old meaning (the hidden buttons in SettingsView) and ⌥ letters type.
                if !AppDelegate.recordingKey,
                   let press = ListKey.press(keyCode: event.keyCode, command: mods.contains(.command), option: mods.contains(.option),
                                             control: mods.contains(.control), shift: mods.contains(.shift)) {
                    let textFocused = w.firstResponder is NSText
                    if case .control = press {} else if textFocused { return event }
                    NotificationCenter.default.post(name: Notification.Name("listKey"), object: press)
                    return nil
                }
            }
            guard event.keyCode == UInt16(kVK_ANSI_W),
                  event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
                  let w = event.window, !(w is NSPanel), w.sheetParent == nil, w.attachedSheet == nil,
                  w.styleMask.contains(.titled), w.styleMask.contains(.closable) else { return event }
            w.performClose(nil)
            return nil
        }
        model.lastRunUnclean = HealthLog.starting()
        if !testing {
            // Only one copy: the one that started first stays.
            if KeeperJob.mustQuitForEarlierCopy() { NSApp.terminate(nil); return }
            KeeperJob.rememberWish()
            if Keeper.handsOver(wanted: KeeperJob.wanted, openedByKeeper: KeeperJob.openedByKeeper,
                                plain: KeeperJob.plain, inApplications: KeeperJob.inApplications) {
                if KeeperJob.handOver() { NSApp.terminate(nil); return }
            } else if KeeperJob.openedByKeeper {
                KeeperJob.writeFile()
            }
            // A polite stop from outside (the Mac shutting down, an update) ends the app cleanly, like Quit.
            signal(SIGTERM, SIG_IGN)
            let stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
            stop.setEventHandler { NSApp.terminate(nil) }
            stop.resume()
            stopSignal = stop
        }

        // A saved place in the menu bar, right of Tidy Bar's line, so the icon always shows.
        let placeKey = "NSStatusItem Preferred Position launchMate"
        if UserDefaults.standard.object(forKey: placeKey) == nil { UserDefaults.standard.set(310, forKey: placeKey) }
        statusItem = NSStatusBar.system.statusItem(withLength: RocketIcon.barWidth)
        statusItem.autosaveName = "launchMate"
        statusItem.button?.image = withIPad(RocketIcon.image())
        statusItem.button?.setAccessibilityLabel("AMS Launch Mate")
        watchIPadScreen()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        bar = BarController(model: model)
        RunningApps.start()
        restoreSavedTimers()
        restorePlan()
        AppDelegate.ownLink = { [weak self] s in self?.handleLink(s) }
        model.addStarterPlanOnce()
        model.movePlanWarningsOnce()   // 0.39
        model.movePlanKeyToChooserOnce()   // 0.40
        model.moveFocusColoursOnce()   // 0.40.1
        model.renameFocusKeyOnce()   // 0.41
        // 0.40: the Start button on Settings › Timer plans.
        NotificationCenter.default.addObserver(self, selector: #selector(runningPlanSaved(_:)), name: Notification.Name("runningPlanSaved"), object: nil)   // 0.43
        // 0.50: the Stop button on the plan that runs (Settings › Focus timer); Settings stays open.
        NotificationCenter.default.addObserver(forName: Notification.Name("stopPlan"), object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self, let id = note.object as? String, self.model.planRun?.planID == id else { return }
                self.stopPlan()
            }
        }
        NotificationCenter.default.addObserver(forName: Notification.Name("startPlan"), object: nil, queue: .main) { [weak self] note in
            guard let id = note.object as? String else { return }
            MainActor.assumeIsolated {
                guard let self, let p = self.model.library.activePlans.first(where: { $0.id == id }) else { NSSound.beep(); return }
                guard !p.cleaned().steps.isEmpty else { NSSound.beep(); return }   // stays open: nothing to start
                self.startPlan(p)
                self.settingsWindow?.close()
            }
        }
        addFocusKeyWhenCloudRead(tries: 6)
        bar.onSettings = { [weak self] line in
            guard let self else { return }
            let group = line.flatMap { self.model.snippet(for: $0) }?.groupID
            self.openSettings(page: SettingsJump.page(forLineID: line?.id), group: group)
        }
        bar.staysOpen = testing
        bar.onRun = { [weak self] line, alt in self?.run(line, alt: alt) }

        tap.onDoubleCommand = { [weak self] in self?.bar.toggle() }
        tap.onSnippet = { [weak self] hit in
            // A moment later, so the keyword's last letter has reached the app before it is taken away.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { self?.expand(hit) }
        }
        tap.watchesSnippets = { [weak self] in
            guard let self, !self.bar.isOpen, self.fillIn.windowNumber == nil else { return false }
            if NSApp.isActive { return false }   // never inside the app's own windows
            let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
            return !self.model.library.offApps.contains(front)
        }
        tap.onDoubleExpansion = { [weak self] in self?.model.alfredDoubles = true }
        tap.onUndoExpansion = { [weak self] memory in
            // The owner's own Backspace has taken one letter; the rest of the text goes, then the keyword is typed again.
            // Waits a moment: if any other key comes (Backspace held or pressed twice) or another app comes to the front,
            // nothing is erased, so none of the owner's own letters can go.
            let count = self?.tap.keyCount ?? 0
            let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                guard Permission.typing.isGiven, let self, self.tap.keyCount == count,
                      NSWorkspace.shared.frontmostApplication?.processIdentifier == front else { return }
                Typist.type(Rendered(text: memory.typed), erase: memory.eraseAfterBackspace)
                self.tap.forgetTyped()
            }
        }
        tap.setKeywords(from: model.library)
        if !testing { registerPickerKey() }
        ownKeys.register()
        hyperTap.onOwnKey = { [weak self] code in
            // The key watcher calls on the main thread.
            MainActor.assumeIsolated { self?.ownKeys.hyperPressed(keyCode: code) ?? false }
        }
        hyperTap.onCard = { [weak self] show in
            MainActor.assumeIsolated { if show { self?.card.show(sticky: false) } else { self?.card.hide() } }
        }
        applyHyper()
        model.onLibraryChange = { [weak self] in
            guard let self else { return }
            self.tap.setKeywords(from: self.model.library)
            self.ownKeys.register()
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                                          object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.tap.forgetTyped() }
        }

        if testing {
            // On a test folder the app shows as a normal app (Dock icon), so click checks can find it,
            // and it never watches the keyboard (the real copy does that).
            NSApp.setActivationPolicy(.regular)
        } else {
            startWatchingKeys()
            if !UserDefaults.standard.bool(forKey: "didFirstStart") {
                UserDefaults.standard.set(true, forKey: "didFirstStart")
                LoginItem.set(true)
                openSettings(page: Permission.keys.isGiven && Permission.typing.isGiven ? "guide" : "permissions")
            }
        }
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleURL(_:reply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass),
                                                     andEventID: AEEventID(kAEGetURL))
    }

    /// The key watcher starts as soon as the Mac allows it; until then this looks again every two seconds.
    private func startWatchingKeys() {
        startWatchdog()
        if tap.start() { return }
        watch = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self else { return }
                self.model.retrySave()
                if self.tap.start() { timer.invalidate(); self.watch = nil }
            }
        }
    }

    /// Every 5 seconds, and at once after the Mac wakes: are the key listeners still alive?
    private func startWatchdog() {
        guard guardTimer == nil else { return }
        let revived: (String) -> Void = { [weak self] name in
            let warn = HealthLog.listenerRestarted(name)
            Task { @MainActor in self?.model.listenerWarning = warn }
        }
        tap.onRevive = revived
        hyperTap.onRevive = revived
        guardTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tap.checkAlive(); self?.hyperTap.checkAlive() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.tap.checkAlive(); self?.hyperTap.checkAlive() }
        }
    }

    var keysAreWatched: Bool { tap.isRunning }
    var hyperIsWatched: Bool { hyperTap.isRunning }
    /// "Check now" on the Self-check page.
    func checkListenersNow() { tap.checkAlive(); hyperTap.checkAlive() }

    // MARK: The Hyper key and keys of their own (0.4)

    /// Makes the Mac match the switch on Settings › Keys: Caps Lock → Hyper, or Caps Lock as it was.
    /// A test copy never changes the keyboard, unless a check asks for the watcher alone (AMS_LAUNCH_HYPERTEST=1).
    func applyHyper() {
        let testing = AppModel.testFolder != nil
        if testing {
            if ProcessInfo.processInfo.environment["AMS_LAUNCH_HYPERTEST"] == "1" { _ = hyperTap.start() }
            return
        }
        if HyperSettings.isOn {
            model.hyperState = CapsLockSwitch.set(on: true)
            if model.hyperState == .on {
                model.hyperNeedsPermission = !hyperTap.start()
                if model.hyperNeedsPermission { retryHyper() }
            } else {
                hyperTap.stop()
            }
        } else {
            hyperTap.stop()
            model.hyperNeedsPermission = false
            model.hyperState = CapsLockSwitch.set(on: false)
        }
    }

    /// The watcher starts as soon as the Mac allows it.
    private func retryHyper() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, HyperSettings.isOn, self.model.hyperNeedsPermission else { return }
            self.model.hyperNeedsPermission = !self.hyperTap.start()
            if self.model.hyperNeedsPermission { self.retryHyper() }
        }
    }

    /// While a new key is being pressed in Settings, no key of the user's own may fire.
    func pauseOwnKeys() { ownKeys.pause(); pickerKey.unregister(); launcherKey.unregister() }
    func resumeOwnKeys() { ownKeys.resume(); registerPickerKey() }

    func showCard() { bar.close(); card.show(sticky: true) }
    func tryKey(_ key: OwnKey) { OwnKeyCenter.open(key, in: model.library) }

    /// Caps Lock is Caps Lock again while the app is not running.
    func applicationWillTerminate(_ note: Notification) {
        HealthLog.endingCleanly()
        if AppModel.testFolder == nil, HyperSettings.isOn { CapsLockSwitch.set(on: false) }
    }

    /// The snippet picker's own key (Settings › The bar). Another app may use it already: the page says so.
    func registerPickerKey() {
        // A test copy never takes the key from the real app.
        guard AppModel.testFolder == nil else { model.pickerKeyTaken = false; model.launcherKeyTaken = false; return }
        let ok = pickerKey.register(PickerKey.key) { [weak self] in self?.openSnippetPicker() }
        model.pickerKeyTaken = !ok
        let launcherOk = launcherKey.register(LauncherKey.key) { [weak self] in self?.bar.toggle() }
        model.launcherKeyTaken = !launcherOk
    }
    /// While a new key is being pressed on Settings › The bar, the old one must not fire.
    func pausePickerKey() { pickerKey.unregister(); launcherKey.unregister() }

    func openSnippetPicker() {
        if bar.isOpen && bar.state.snippetsOnly { bar.close() } else { bar.open(snippetsOnly: true) }
    }

    /// The marked text becomes a new snippet: the editor opens with it filled in.
    @objc func newSnippetFromMarked() {
        bar.close()
        MarkedText.read { [weak self] text in self?.openNewSnippet(text: text) }
    }

    func openNewSnippet(text: String, keyword: String = "") {
        openSettings(page: "snippets")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            NotificationCenter.default.post(name: Notification.Name("newSnippetText"), object: text, userInfo: ["keyword": keyword])
        }
    }

    // MARK: Menu bar menu

    static func symbol(_ name: String) -> NSImage? {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        image?.isTemplate = true
        return image
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if model.saveProblem != nil {
            let warn = item("Could not save your things", #selector(openSettingsFromMenu), symbol: "exclamationmark.triangle")
            warn.attributedTitle = NSAttributedString(string: "Could not save your things", attributes: [.foregroundColor: NSColor.systemRed])
            menu.addItem(warn)
            menu.addItem(.separator())
        }
        if model.cloud.state == .damaged {
            let warn = item("The shared file in iCloud cannot be read", #selector(openCloud), symbol: "exclamationmark.triangle")
            warn.attributedTitle = NSAttributedString(string: "The shared file in iCloud cannot be read", attributes: [.foregroundColor: NSColor.systemRed])
            menu.addItem(warn)
            menu.addItem(.separator())
        }
        if model.alfredDoubles {
            let warn = item("Alfred is expanding snippets too", #selector(newSnippet), symbol: "exclamationmark.triangle")
            warn.attributedTitle = NSAttributedString(string: "Alfred is expanding snippets too", attributes: [.foregroundColor: NSColor.systemRed])
            menu.addItem(warn)
            menu.addItem(.separator())
        }
        if model.listenerWarning {
            let text = "A key listener keeps stopping — see Self-check"
            let warn = item(text, #selector(openSelfCheck), symbol: "exclamationmark.triangle")
            warn.attributedTitle = NSAttributedString(string: text, attributes: [.foregroundColor: NSColor.systemRed])
            menu.addItem(warn)
            menu.addItem(.separator())
        }
        if AppModel.testFolder == nil, !(Permission.keys.isGiven && Permission.typing.isGiven) {
            menu.addItem(item("Allow keys and typing…", #selector(openPermissions), symbol: "exclamationmark.triangle"))
            menu.addItem(.separator())
        }
        if let run = model.planRun {   // 0.38: the running plan, its steps, Skip and Stop
            let now = Date()
            let left = max(1, run.stepLeft(now: now))
            let week = model.doneThisWeek(run.planID)   // 0.39
            let clock = DateFormatter(); clock.dateFormat = "HH:mm"
            // 0.50: the head also says when the whole plan ends; a paused plan says so (nobody knows its end).
            var words = run.isPaused ? "\(run.name) — paused" : "\(run.name) — \(TimerAsk.words(left)) left"
            if let end = run.endTime(now: now) { words += " · ends \(clock.string(from: end))" }
            if week > 0 { words += " · done \(PlanLog.words(week))" }
            let head = NSMenuItem(title: words, action: nil, keyEquivalent: "")
            head.isEnabled = false
            head.image = Self.symbol(model.library.plans.first { $0.id == run.planID }?.icon ?? "timer")   // 0.42: the plan's icon
            menu.addItem(head)
            // 0.50: the plan as one coloured bar (as in the plan window), the done steps pale, a mark where it is now.
            let strip = NSMenuItem(title: "", action: nil, keyEquivalent: "")
            strip.view = PlanBarRow(steps: run.steps, index: run.index, share: run.share(now: now))
            strip.isEnabled = false
            menu.addItem(strip)
            let starts = run.startTimes(now: now)
            for (i, step) in run.steps.enumerated() {
                let it = NSMenuItem(title: "\(step.name) · \(step.minutes) min", action: #selector(planStepShown), keyEquivalent: "")
                it.target = self   // shown in full colour, does nothing
                it.indentationLevel = 1
                it.image = Self.symbol(step.icon)   // 0.42: the step's icon
                if i < run.index {   // done: a tick, and grey (0.49.1), so the step that runs now stands out
                    it.state = .on
                    it.attributedTitle = NSAttributedString(string: it.title, attributes: [
                        .foregroundColor: NSColor.secondaryLabelColor, .font: NSFont.menuFont(ofSize: 0)])
                }
                if i == run.index {
                    // 0.49.1: the step that runs now is a full-colour bar across the menu, white bold words.
                    // Before: green bold words with a small ▶, one line among the others.
                    // 0.50: paused, it shows the pause mark and what is left of it.
                    it.title = run.isPaused ? "\(step.name) · paused, \(TimerAsk.words(left)) left" : "\(step.name) · \(step.minutes) min — now"
                    it.view = RunningStepRow(colour: Palette.nsColour(named: step.colour) ?? NSColor.controlAccentColor,
                                             symbol: step.icon, words: it.title, paused: run.isPaused)
                    // Its own view draws no highlight: the line is shown, not chosen (arrow keys pass over it).
                    it.action = nil; it.target = nil; it.isEnabled = false
                }
                if i > run.index, i < starts.count, let at = starts[i] {   // 0.50: when it starts by the clock
                    let t = NSMutableAttributedString(string: it.title, attributes: [.font: NSFont.menuFont(ofSize: 0)])
                    t.append(NSAttributedString(string: " · \(clock.string(from: at))", attributes: [
                        .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuFont(ofSize: 0).pointSize, weight: .regular),
                        .foregroundColor: NSColor.secondaryLabelColor]))
                    it.attributedTitle = t
                    it.setAccessibilityLabel("\(it.title), starts at \(clock.string(from: at))")
                }
                menu.addItem(it)
            }
            // 0.50: Pause / Go on, and 5 more minutes for the step that runs.
            menu.addItem(run.isPaused ? item("Go on", #selector(togglePlanPause), symbol: "play")
                                      : item("Pause the plan", #selector(togglePlanPause), symbol: "pause"))
            let more = item("5 more minutes for \(run.step.name)", #selector(morePlanMinutes(_:)), symbol: "plus.circle")
            more.tag = run.index
            if run.extended(by: 5, now: now) == nil {   // at 600 minutes a step cannot grow
                more.action = nil
                more.toolTip = "A step can be \(PlanRun.longestStep) minutes at most"
            }
            menu.addItem(more)
            let next = run.index + 1 < run.steps.count ? "Skip to \(run.steps[run.index + 1].name)" : "Skip — end the plan"
            menu.addItem(item(next, #selector(skipPlanStep), symbol: "forward.end"))
            menu.addItem(item("Stop the plan", #selector(stopPlanFromMenu), symbol: "stop"))
            menu.addItem(.separator())
        }
        let open = item("Open the bar", #selector(toggleBar), symbol: "magnifyingglass")
        open.toolTip = "Or tap ⌘ twice"
        menu.addItem(open)
        let picker = item("Pick a snippet", #selector(pickSnippetFromMenu), symbol: "text.cursor")
        picker.toolTip = PickerKey.key == nil ? "Its own key is off (Settings › The bar)" : "Or press \(PickerKey.text)"
        menu.addItem(picker)
        // 0.48: Focus timer — pick a plan to start, or open the plans page.
        let focus = NSMenuItem(title: "Focus timer", action: nil, keyEquivalent: "")
        focus.image = Self.symbol(TimerPlan.plainSymbol)   // 0.49.1: the target (was the numbered list)
        let sub = NSMenu()
        for plan in model.library.activePlans {
            let it = NSMenuItem(title: "Start \(plan.name)", action: #selector(startPlanFromMenu(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = plan.id
            it.image = Self.symbol(plan.icon)
            sub.addItem(it)
        }
        if !model.library.activePlans.isEmpty { sub.addItem(.separator()) }
        sub.addItem(item("All focus plans…", #selector(openPlansFromMenu), symbol: "list.bullet"))
        focus.submenu = sub
        menu.addItem(focus)
        menu.addItem(item("New snippet…", #selector(newSnippet), symbol: "plus"))
        menu.addItem(item("New snippet from marked text", #selector(newSnippetFromMarked), symbol: "text.badge.plus"))
        menu.addItem(item("How it works", #selector(openGuide), symbol: "book"))
        menu.addItem(.separator())
        let v = NSMenuItem(title: "Version \(Guide.version) (\(Guide.build))", action: nil, keyEquivalent: "")
        v.isEnabled = false
        v.image = Self.symbol("info.circle")
        menu.addItem(v)
        menu.addItem(item("Settings…", #selector(openSettingsFromMenu), key: ",", symbol: "gearshape"))
        menu.addItem(item("Quit AMS Launch Mate", #selector(quit), key: "q", symbol: "power"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "", symbol: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        i.image = Self.symbol(symbol)
        return i
    }

    @objc private func toggleBar() { bar.toggle() }
    @objc private func startPlanFromMenu(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let p = model.library.activePlans.first(where: { $0.id == id }) else { return }
        startPlan(p)
    }
    @objc private func openPlansFromMenu() { openSettings(page: "plans") }
    @objc private func openSettingsFromMenu() { openSettings(page: nil) }
    @objc private func openPermissions() { openSettings(page: "permissions") }
    @objc private func openSelfCheck() { openSettings(page: "selfcheck") }
    @objc private func openGuide() { openSettings(page: "guide") }
    @objc private func openCloud() { openSettings(page: "cloud") }
    @objc private func newSnippet() { openSettings(page: "snippets") }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func pickSnippetFromMenu() { bar.open(snippetsOnly: true) }

    // MARK: Windows

    /// The app is opened again while it runs (its name typed in Alfred or Spotlight, a double click in
    /// Finder): it has no Dock icon and no window of its own, so it shows its settings window —
    /// on the Permissions page while the Mac has not allowed keys and typing yet.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        let allowed = Permission.keys.isGiven && Permission.typing.isGiven
        openSettings(page: allowed || AppModel.testFolder != nil ? nil : "permissions")
        return false
    }

    /// 0.20: the group a fresh Snippets page shows first (⌘, from the bar on a snippet line).
    enum SnippetsJump { static var pending: String? }

    /// 0.20: true while a key is being recorded — Esc then cancels the recording, not the window.
    static var recordingKey = false

    /// Settings on a page, with a snippet group chosen there (⌘, from the bar on a snippet line).
    func openSettings(page: String?, group: String?) {
        SnippetsJump.pending = group
        openSettings(page: page)
        guard let group else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            NotificationCenter.default.post(name: Notification.Name("showGroup"), object: group)
        }
    }

    func openSettings(page: String?) {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            w.title = "AMS Launch Mate"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
            // The page inside can make the window wider after it opened (0.8.3 only looked at the
            // moment of opening): look again at every size change, so it never sticks out.
            NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: w, queue: .main) { n in
                if let win = n.object as? NSWindow, !win.inLiveResize { Self.fitOnScreen(win) }
            }
            // 0.20: a key recording ends with the window (⌘W / Esc / red button keep the page alive).
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
                AppDelegate.recordingKey = false
                NotificationCenter.default.post(name: Notification.Name("stopRecording"), object: nil)
            }
        }
        bar.close()
        if let w = settingsWindow { Self.fitOnScreen(w) }
        if AppModel.isDemo, ProcessInfo.processInfo.environment["AMS_LAUNCH_BEHIND"] == "1" {
            // 0.49.1, pictures while he works: a test copy's window stays behind everything and never takes a key.
            settingsWindow?.orderBack(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            settingsWindow?.makeKeyAndOrderFront(nil)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            if let w = self?.settingsWindow { Self.fitOnScreen(w) }
        }
        if let page {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                NotificationCenter.default.post(name: Notification.Name("showPage"), object: page)
            }
        }
    }

    /// Puts the whole window on the screen the pointer is on: shrinks it if it is larger than the
    /// screen, moves it in if any edge is outside, and centres it if it was not on that screen at all.
    static func fitOnScreen(_ w: NSWindow) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? w.screen ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        var f = w.frame
        f.size.width = min(f.width, area.width)
        f.size.height = min(f.height, area.height)
        if !area.intersects(f) || f.midX < area.minX || f.midX > area.maxX {
            f.origin = NSPoint(x: area.midX - f.width / 2, y: area.midY - f.height / 2)
        }
        if f.maxX > area.maxX { f.origin.x = area.maxX - f.width }
        if f.minX < area.minX { f.origin.x = area.minX }
        if f.maxY > area.maxY { f.origin.y = area.maxY - f.height }
        if f.minY < area.minY { f.origin.y = area.minY }
        if f != w.frame { w.setFrame(f, display: true) }
    }

    /// Closes the app and opens it again (the Mac wants that after a new permission).
    func reopenApp() {
        let path = Bundle.main.bundlePath
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", path]
        try? task.run()
        NSApp.terminate(nil)
    }

    // MARK: What a line in the bar does

    private func run(_ line: Candidate, alt: Bool) {
        if Commands2Runner.run(line, alt: alt, bar: bar, model: model) { return }   // 0.19: to-do, quit, Bluetooth, new Mac commands
        model.notePick(line.id, typed: bar.state.typed)
        switch line.kind {
        case .app:
            guard let app = model.app(for: line) else { return }
            let url = URL(fileURLWithPath: app.path)
            bar.close()
            if alt { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            else { NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) }
        case .link where line.id.hasPrefix("searchhint:"):
            bar.retype(line.keyword + " ")
            return
        case .link where line.id.hasPrefix("web:") || line.id.hasPrefix("search:"):
            if alt { copy(line.detail); bar.flash("Copied"); return }
            bar.close()
            guard let url = URL(string: line.detail) else { return }
            NSWorkspace.shared.open(url)
            if line.id.hasPrefix("search:") {
                let sid = line.id.split(separator: ":", omittingEmptySubsequences: false).dropFirst().first.map(String.init) ?? ""
                if let s = model.library.activeSearches.first(where: { $0.id == sid }) { Speaker.say(s.say) }
            }
        case .link:
            guard let link = model.link(for: line) else { return }
            if alt { copy(link.target); bar.flash("Copied"); return }
            bar.close()
            Self.open(link)
        case .snippet:
            guard let snippet = model.snippet(for: line) else { return }
            if alt {
                copy(Placeholders.render(snippet.text, clipboard: clipboardText(for: snippet.text)).text)
                bar.flash("Copied")
                return
            }
            bar.close()
            // The app the user was in has the keyboard again a moment after the bar is gone.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.type(snippet, erase: 0) }
        case .command where line.id.hasPrefix("shortcut:"):
            guard let name = Shortcuts.name(of: line) else { return }
            if alt {
                bar.close()
                if let link = Shortcuts.editLink(name), let url = URL(string: link) { NSWorkspace.shared.open(url) }
                return
            }
            bar.flash("Running…")
            ShortcutRunner.run(name)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.bar.close() }
        case .command where line.id == "plan:new":   // 0.38
            bar.close()
            openSettings(page: "plans")
        case .command where line.id.hasPrefix("plan:"):
            guard let plan = model.plan(for: line) else { NSSound.beep(); return }
            if alt { bar.close(); openSettings(page: "plans"); return }
            startPlan(plan)
        case .command where line.id == "desk:new":
            bar.close()
            openSettings(page: "desks")
        case .command where line.id.hasPrefix("desk:"):
            guard let desk = model.desk(for: line) else { NSSound.beep(); return }
            if alt { bar.close(); openSettings(page: "desks"); return }
            runDesk(desk)
        case .command where line.id.hasPrefix("action:"):
            guard let action = model.action(for: line) else { return }
            perform(action)
        case .command:
            bar.close()
            if let command = Command(rawValue: String(line.id.dropFirst("command:".count))) { perform(command) }
        case .file where line.id == SendToPhone.allID:
            let files = model.collection.paths.filter { !HandOverApp.isFolder($0) }
            guard HandOverApp.send(files) else { NSSound.beep(); return }   // the collection stays when the send fails
            model.collection.empty()
            bar.flash(SendToPhone.done)
        case .file where line.id.hasPrefix("collect:"):
            guard let action = FileCollection.Action(rawValue: String(line.id.dropFirst("collect:".count))) else { return }
            perform(action)
        case .file where model.filePath(for: line).map { ShotAsk.isShot($0) && ShotAsk.counts(name: ($0 as NSString).lastPathComponent) } == true:
            // 0.21: a screenshot from the history. ↩ copies the picture; ⌘↩ opens it in Hand Over with its marks.
            guard let path = model.filePath(for: line), let png = try? Data(contentsOf: URL(fileURLWithPath: path)) else { NSSound.beep(); return }
            if alt {
                guard HandOverApp.openShot(path) else { NSSound.beep(); return }
                bar.close()
                return
            }
            let pb = NSPasteboard.general
            pb.clearContents()
            let item = NSPasteboardItem()
            item.setData(png, forType: .png)
            guard pb.writeObjects([item]) else { NSSound.beep(); return }
            bar.flash("Copied — \u{2318}V pastes it")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.bar.close() }
        case .file:
            guard let path = model.filePath(for: line) else { return }
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: path) else { return }
            bar.close()
            if alt { NSWorkspace.shared.activateFileViewerSelecting([url]) } else { NSWorkspace.shared.open(url) }
        case .answer where line.id.hasPrefix("bright:"):
            if let level = Int(line.id.dropFirst("bright:".count)) { setBrightness(level) }
        case .answer where line.id.hasPrefix("timer:start:"):
            if let secs = Int(line.id.dropFirst("timer:start:".count)) { startTimer(secs) }
        case .answer where line.id == "plan:skip":   // 0.38
            skipPlanStep()
        case .answer where line.id == "plan:stop":
            stopPlan()
            bar.flash("Plan stopped")
        case .answer where line.id.hasPrefix("timer:stop:"):
            model.timers.removeAll { "timer:stop:\($0.id)" == line.id }
            timerLengths = timerLengths.filter { id, _ in model.timers.contains { $0.id == id } }
            TimerKeeper.save(model.timers, timerLengths)
            updateCountdown()
            bar.flash("Timer stopped")
        case .answer where line.id == "timer:hint":
            return
        case .answer where line.id.hasPrefix("speed:"):
            openSpeedWindow()
        case .answer where line.id == "translate:wait" || line.id == "translate:failed":
            return
        case .answer where line.id == "translate:missing":
            bar.close()
            if let url = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension") { NSWorkspace.shared.open(url) }
        case .answer where line.id == "battery:reading" || line.id == "speed:running" || line.id == "battery:none" || line.id == "net:reading"
            || line.id == "shot:reading" || line.id == "shot:none":   // 0.22: nothing to copy on these
            return
        case .answer:
            copy(line.title)
            bar.flash("Copied")
        }
    }

    /// The menu bar shows the time left of the next timer, beside the rocket (0.5.1).
    private func updateCountdown() {
        countdown?.invalidate(); countdown = nil
        // 0.50: a paused plan stands still, so a plain timer that runs beside it is the one to show.
        let timerEnd = model.timers.map(\.end).min()
        let planPaused = model.planRun?.isPaused == true
        let showsPause = planPaused && timerEnd == nil
        guard let next = (planPaused ? timerEnd : nil) ?? model.planRun?.stepEnd ?? timerEnd else {
            statusItem.length = RocketIcon.barWidth
            statusItem.button?.title = ""; timerText = ""
            statusItem.button?.imagePosition = .imageOnly
            shaker?.invalidate(); shaker = nil
            statusItem.button?.image = withIPad(RocketIcon.image())
            return
        }
        // Small digits that are all equally wide, and a fixed width, so the menu bar never shifts (0.5.1).
        let long = showsPause ? (model.planRun?.pausedLeft ?? 0) >= 3600 : next.timeIntervalSinceNow >= 3600
        statusItem.button?.font = .monospacedDigitSystemFont(ofSize: 9, weight: .medium)
        statusItem.length = (long ? 70 : 52) + (model.planRun != nil ? 13 : 0)   // 0.25: smaller digits + room for a sparkle; 0.42 + the step's icon
        statusItem.button?.imagePosition = .imageOnly   // 0.27: rocket, digits and stars are one picture
        statusItem.button?.title = ""
        if showsPause {   // 0.50: nothing moves while the plan is paused (drawn once, below)
            shaker?.invalidate(); shaker = nil
        } else if shaker == nil {   // the flame slowly stretches and shrinks while a timer runs (one breath = 2.4 s)
            let begin = Date()
            shaker = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
                let wave = sin(Date().timeIntervalSince(begin) / 2.4 * 2 * .pi)
                guard let self else { return }
                self.drawTimerText()
                self.statusItem.button?.image = self.timerPicture(self.rocketWithStar(self.withIPad(RocketIcon.image(flame: 0.95 + 0.5 * CGFloat(wave)))))
            }
            sparkleAt = Date().addingTimeInterval(Double.random(in: 2...5))
            aboveAt = Date().addingTimeInterval(Double.random(in: 1...3))
        }
        func tick() {
            // 0.50: a paused plan shows what is left of its step, standing still.
            let left = showsPause ? (self.model.planRun?.pausedLeft ?? 0) : max(0, Int(next.timeIntervalSinceNow.rounded(.up)))
            let t = left >= 3600 ? String(format: "%d:%02d:%02d", left / 3600, left % 3600 / 60, left % 60) : String(format: "%d:%02d", left / 60, left % 60)
            timerText = t
            drawTimerText()
        }
        tick()
        if showsPause { statusItem.button?.image = timerPicture(rocketWithStar(withIPad(RocketIcon.image(flame: 0.95)))) }
        countdown = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            // Wall clock, so a timer still ends on time after the Mac slept.
            if let self, self.checkPlan() { return }
            if let self, let due = self.model.timers.first(where: { $0.end <= Date() }) {
                self.model.timers.removeAll { $0.id == due.id }
                let length = self.timerLengths.removeValue(forKey: due.id) ?? 0
                TimerKeeper.save(self.model.timers, self.timerLengths)
                self.updateCountdown()
                self.timerDone.show(length)
                return
            }
            tick()
        }
    }

    // MARK: 0.29 — the iPad sign on the rocket while the iPad is a screen

    private var iPadOn = false

    /// Looks again whenever the Mac's screens change (iPad on, off, mirrored), and at start.
    private func watchIPadScreen() {
        let me = Unmanaged.passUnretained(self).toOpaque()
        CGDisplayRegisterReconfigurationCallback({ _, flags, info in
            guard let info, !flags.contains(.beginConfigurationFlag) else { return }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(info).takeUnretainedValue()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { delegate.updateIPadMark() }
        }, me)
        updateIPadMark()
    }

    func updateIPadMark() {
        let on = !AppModel.isDemo && SidecarIO.isOn
        guard on != iPadOn else { return }
        iPadOn = on
        if model.planRun?.isPaused == true { updateCountdown() }   // 0.50: nothing redraws a paused plan's picture otherwise
        statusItem.button?.setAccessibilityLabel(on ? "AMS Launch Mate — iPad is a screen" : "AMS Launch Mate")
        if model.timers.isEmpty && model.planRun == nil { statusItem.button?.image = withIPad(RocketIcon.image()) }
    }

    /// A small orange iPad at the lower right of the rocket (in place of the small star there); same size, same width.
    private func withIPad(_ rocket: NSImage) -> NSImage {
        guard iPadOn else { return rocket }
        let image = NSImage(size: rocket.size, flipped: false) { rect in
            rocket.draw(in: rect)
            let s = rect.width / 18
            let pad = NSRect(x: 9.6 * s, y: 0.4 * s, width: 8.2 * s, height: 5.8 * s)
            NSGraphicsContext.current?.compositingOperation = .clear
            NSBezierPath(roundedRect: pad.insetBy(dx: -0.8 * s, dy: -0.8 * s), xRadius: 1.6 * s, yRadius: 1.6 * s).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            // 0.29: orange, shaped like an iPad lying sideways: rounded body, white screen, camera dot on the left edge.
            let orange = NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(red: 1, green: 0.62, blue: 0.27, alpha: 1) : NSColor(red: 0.85, green: 0.40, blue: 0.04, alpha: 1) }
            orange.setFill()
            NSBezierPath(roundedRect: pad, xRadius: 1.6 * s, yRadius: 1.6 * s).fill()
            NSColor.white.setFill()
            let screen = NSRect(x: pad.minX + 1.5 * s, y: pad.minY + 0.8 * s, width: pad.width - 2.3 * s, height: pad.height - 1.6 * s)
            NSBezierPath(roundedRect: screen, xRadius: 0.5 * s, yRadius: 0.5 * s).fill()
            NSBezierPath(ovalIn: NSRect(x: pad.minX + 0.45 * s, y: pad.midY - 0.3 * s, width: 0.6 * s, height: 0.6 * s)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// 0.26.1: the rocket with a small four-point star in its top-right corner, as bright as sparkleGlow.
    private func rocketWithStar(_ rocket: NSImage) -> NSImage {
        guard sparkleGlow > 0.01 else { return rocket }
        let glow = sparkleGlow, size = sparkleSize * (0.6 + 0.4 * glow), colour = sparkleColour
        let image = NSImage(size: rocket.size, flipped: false) { rect in
            rocket.draw(in: rect)
            let c = NSPoint(x: rect.maxX - size / 2, y: rect.maxY - size / 2), r = size / 2, w = r * 0.28
            let star = NSBezierPath()
            star.move(to: NSPoint(x: c.x, y: c.y + r))
            star.line(to: NSPoint(x: c.x + w, y: c.y + w)); star.line(to: NSPoint(x: c.x + r, y: c.y))
            star.line(to: NSPoint(x: c.x + w, y: c.y - w)); star.line(to: NSPoint(x: c.x, y: c.y - r))
            star.line(to: NSPoint(x: c.x - w, y: c.y - w)); star.line(to: NSPoint(x: c.x - r, y: c.y))
            star.line(to: NSPoint(x: c.x - w, y: c.y + w)); star.close()
            colour.withAlphaComponent(glow).setFill(); star.fill()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// 0.25: yellow digits; about every 5 s (3–7 s, at random) a small star twinkles beside them for 0.9 s.
    private func drawTimerText() {
        guard !timerText.isEmpty, let button = statusItem.button, !(model.timers.isEmpty && model.planRun == nil) else { return }
        // 0.26: dark orange (readable on a light menu bar), a brighter orange at night.
        var orange = NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.0, green: 0.58, blue: 0.2, alpha: 1) : NSColor(srgbRed: 0.80, green: 0.30, blue: 0.0, alpha: 1) }
        // 0.38: while a plan runs, the digits take the colour of its step (Work orange, Pause green …).
        if let run = model.planRun, run.step.colour != "orange", let c = Palette.nsColour(named: run.step.colour) { orange = c }
        let sparkles = (UserDefaults.standard.object(forKey: "timerSparkles") as? Bool) ?? true
        // 0.50: a paused plan never blinks; a plain timer beside it does.
        let paused = model.planRun?.isPaused == true
        let lastTen = (((paused ? nil : model.planRun?.stepEnd) ?? model.timers.map(\.end).min())?.timeIntervalSinceNow ?? 99) <= 10
        let digits: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .semibold),
            .foregroundColor: orange, .baselineOffset: 1]
        // 0.26.1: the star twinkles ON the rocket (top-right corner), never beside the numbers,
        // so the timer takes only the room of its digits.
        let out = NSMutableAttributedString(string: " ")
        out.append(NSAttributedString(string: timerText, attributes: digits))
        let age = Date().timeIntervalSince(sparkleAt)
        sparkleGlow = 0
        if sparkles && age >= 0 && age < 0.9 {
            sparkleGlow = CGFloat(sin(age / 0.9 * .pi))   // grows, then fades
        } else if age >= 0.9 {
            sparkleAt = Date().addingTimeInterval(lastTen ? 0.3 : Double.random(in: 3...7))
        }
        sparkleColour = lastTen ? .systemYellow : orange
        sparkleSize = lastTen ? 10 : 8
        // 0.27: a second, smaller star twinkles just above the digits, at a random place, every 2–5 s.
        let aAge = Date().timeIntervalSince(aboveAt)
        aboveGlow = 0
        if sparkles && aAge >= 0 && aAge < 0.8 {
            aboveGlow = CGFloat(sin(aAge / 0.8 * .pi))
        } else if aAge >= 0.8 {
            aboveAt = Date().addingTimeInterval(lastTen ? 0.2 : Double.random(in: 2...5))
            aboveX = CGFloat.random(in: 0.1...0.9)
        }
        let widest = NSMutableAttributedString(string: " ")
        widest.append(NSAttributedString(string: timerText.count > 5 ? "0:00:00" : "00:00", attributes: digits))
        let room = (widest.size().width + 24 + (model.planRun != nil ? 13 : 0)).rounded(.up)   // 0.42: + the step's icon
        if abs(statusItem.length - room) > 0.5 { statusItem.length = room }
        timerTitle = out
        _ = button
    }

    /// 0.27: one picture — the rocket on the left, the digits beside it, and the small star above the digits.
    private func timerPicture(_ rocket: NSImage) -> NSImage {
        let text = timerTitle, textSize = text.size()
        // 0.42: while a plan runs, the step's icon (in the step's colour) sits between the rocket and the digits.
        var stepIcon: NSImage?
        // 0.50: paused, the pause mark stands there instead.
        if let run = model.planRun, let base = NSImage(systemSymbolName: run.isPaused ? "pause.fill" : run.step.icon,
                                                       accessibilityDescription: run.isPaused ? "Paused" : run.step.name) {
            let colour = Palette.nsColour(named: run.step.colour) ?? .labelColor
            stepIcon = base.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
                .applying(NSImage.SymbolConfiguration(paletteColors: [colour])))
        }
        let iconW: CGFloat = stepIcon == nil ? 0 : 13
        let width = (rocket.size.width + iconW + textSize.width).rounded(.up), height: CGFloat = 22
        let glow = aboveGlow, colour = sparkleColour, x0 = rocket.size.width + iconW, fx = aboveX
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { rect in
            rocket.draw(in: NSRect(x: 0, y: (height - rocket.size.height) / 2, width: rocket.size.width, height: rocket.size.height))
            if let stepIcon {
                let s = stepIcon.size, scale = min(1, 12 / max(s.width, s.height))
                let w = s.width * scale, h = s.height * scale
                stepIcon.draw(in: NSRect(x: rocket.size.width + (iconW - w) / 2, y: (height - h) / 2, width: w, height: h))
            }
            text.draw(at: NSPoint(x: x0, y: (height - textSize.height) / 2 - 1))
            if glow > 0.01 {
                let r = 2.6 * (0.6 + 0.4 * glow), w = r * 0.28
                let c = NSPoint(x: x0 + 4 + (textSize.width - 6) * fx, y: height - r - 2)   // 0.27.1: 1.5 pt lower, still clear of the digits
                let star = NSBezierPath()
                star.move(to: NSPoint(x: c.x, y: c.y + r))
                star.line(to: NSPoint(x: c.x + w, y: c.y + w)); star.line(to: NSPoint(x: c.x + r, y: c.y))
                star.line(to: NSPoint(x: c.x + w, y: c.y - w)); star.line(to: NSPoint(x: c.x, y: c.y - r))
                star.line(to: NSPoint(x: c.x - w, y: c.y - w)); star.line(to: NSPoint(x: c.x - r, y: c.y))
                star.line(to: NSPoint(x: c.x - w, y: c.y + w)); star.close()
                colour.withAlphaComponent(glow).setFill(); star.fill()
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    /// A timer (0.5): the bar says it is set and closes; at the end the Mac plays a sound and a window says so.
    private func startTimer(_ seconds: Int) {
        let id = UUID().uuidString
        let end = Date().addingTimeInterval(TimeInterval(seconds))
        model.timers.append((id, end))
        timerLengths[id] = seconds
        TimerKeeper.save(model.timers, timerLengths)
        updateCountdown()
        bar.flash("Timer set: \(TimerAsk.words(seconds))")
    }

    // MARK: 0.38 — timer plans

    /// Starts a plan from its first step; a plan already running is replaced.
    private func startPlan(_ raw: TimerPlan) {
        let plan = raw.cleaned()   // plans from iCloud may be untidy
        guard !plan.steps.isEmpty else { bar.flash("This plan has no steps yet"); return }
        if model.planRun?.isPaused == true { Spotify.forget() }   // 0.50: after a pause the music may be his own
        let replaced = model.planRun != nil
        model.planRun = PlanRun(plan: plan, now: Date())
        PlanKeeper.save(model.planRun)
        announce(model.planRun)
        updateCountdown()
        bar.flash((replaced ? "Plan replaced: " : "Plan started: ") + "\(plan.name) — \(plan.steps[0].name) \(plan.steps[0].minutes) min")
        // 0.42: the plan's music. A replaced plan's music stops first, unless the new plan has music of its own.
        // A background sound (made by the app) or nothing ends any earlier plan's Spotify music.
        BackgroundSound.onLost = { [weak self] in self?.musicProblem("Sound: the sound stopped and could not start again") }
        let quiet = model.planRun?.quietNow ?? false   // 0.43: a plan that starts with a break starts silent
        if !BackgroundSound.playForPlan(AppModel.isDemo ? nil : plan.soundID, volume: plan.volume, quiet: quiet) {
            musicProblem("Sound: the Mac has no sound output right now")
        }
        pendingSpotify = nil
        if plan.isSpotify, !quiet { Spotify.play(plan.music) { [weak self] why in self?.musicProblem(why) } }
        else {
            Spotify.pauseIfStartedByPlan()
            if plan.isSpotify, !AppModel.isDemo { pendingSpotify = plan.music }   // starts with the first step that is not a break
        }
    }

    /// 0.43: Spotify music waiting for the first step that is not a break (the plan began with one). Kept over a quit.
    private var pendingSpotify: String? {
        get { UserDefaults.standard.string(forKey: "planMusicPending") }
        set { UserDefaults.standard.set(newValue, forKey: "planMusicPending") }
    }

    /// 0.43: the plan that runs now was saved: its sound, volume and "quiet during breaks" apply at once.
    @objc private func runningPlanSaved(_ n: Notification) {
        guard var run = model.planRun, let p = n.object as? TimerPlan, p.id == run.planID else { return }
        run.quietInBreaks = p.quietInBreaks
        model.planRun = run
        PlanKeeper.save(run)
        if !BackgroundSound.playForPlan(p.soundID, volume: p.volume, quiet: run.quietNow || run.isPaused) {
            musicProblem("Sound: the Mac has no sound output right now")
        }
        applyQuiet(run)
    }

    /// 0.43: quiet during a break step, sound back after it — for the made sounds and for Spotify.
    private func applyQuiet(_ run: PlanRun?, pausing: Bool = false) {
        guard let run, !AppModel.isDemo else { return }
        if run.quietNow || run.isPaused {   // 0.50: a paused plan is quiet too
            BackgroundSound.hush()
            // Pause leaves music alone that he paused himself, and asks Spotify only at the moment of Pause (not
            // again when the paused plan is saved or restored); a break pauses the plan's music as before.
            if run.isPaused && !run.quietNow { if pausing { Spotify.hushIfPlaying() } } else { Spotify.hush() }
        } else {
            if !BackgroundSound.unhush() { musicProblem("Sound: the Mac has no sound output right now") }
            if let uri = pendingSpotify {
                pendingSpotify = nil
                Spotify.play(uri) { [weak self] why in self?.musicProblem(why) }
            } else if Spotify.hushedButGone, let p = model.library.plans.first(where: { $0.id == run.planID }), p.isSpotify {
                // 0.50: Spotify was closed while the plan's music was paused (a pause or a break): the playlist
                // starts anew — else the plan would go on in silence without a word.
                Spotify.play(p.music) { [weak self] why in self?.musicProblem(why) }
            } else {
                Spotify.unhush()
            }
        }
    }

    /// 0.42: music did not start — said in the bar when it is open, else in a small window (never silent).
    private func musicProblem(_ why: String) {
        if bar.isOpen { bar.flash(why, tone: .warn); return }
        let a = NSAlert()
        a.messageText = "The plan runs, but without music"
        a.informativeText = why.replacingOccurrences(of: "Music: ", with: "")
        a.addButton(withTitle: "OK")   // shown once per problem while the app runs (Spotify.tell)
        let isPermission = why.contains("Automation")
        if isPermission { a.addButton(withTitle: "Open Automation settings") }
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertSecondButtonReturn, isPermission,
           let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(u)
        }
    }

    @objc private func skipPlanStep() {
        guard let run = model.planRun else { return }
        if let next = run.skipped(now: Date()) {
            model.planRun = next
            PlanKeeper.save(next)
            applyQuiet(next)   // 0.43
            announce(next)
            updateCountdown()
            if bar.isOpen { bar.flash("Now: \(next.step.name)") }
            splash(done: run.step, index: run.index, of: run.steps.count, next: next.step)
        } else {
            finishPlan(run)
        }
    }

    /// 0.39: the Hyper B key is added only after iCloud was read, so a Hyper B key from the other Mac is seen first.
    private func addFocusKeyWhenCloudRead(tries: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            guard let self else { return }
            switch self.model.cloud.state {
            case .ready, .off, .noFolder:
                self.model.addFocusKeyOnce()
                self.model.movePlanKeyToChooserOnce()   // 0.40: also when the 0.39 key only arrived from iCloud
                self.model.moveFocusColoursOnce()
                self.model.renameFocusKeyOnce()
            default: if tries > 1 { self.addFocusKeyWhenCloudRead(tries: tries - 1) }
            }
        }
    }

    @objc private func stopPlanFromMenu() { stopPlan() }

    /// 0.50, test copies only: a menu cannot be opened for a picture without taking his keys, so the plan's part
    /// of the rocket menu is drawn into Caches/…/menu.png from the real menu lines: their words, icons, ticks and
    /// order are the menu's own, the two coloured rows are the real views; the plain lines are drawn here, so
    /// the Mac's own spacing differs a little.
    private func menuSketch() {
        let m = NSMenu(); menuNeedsUpdate(m)
        guard let stripAt = m.items.firstIndex(where: { $0.view is PlanBarRow }), stripAt > 0 else { return }
        let items = Array(m.items[(stripAt - 1)...].prefix { !$0.isSeparatorItem })
        let font = NSFont.menuFont(ofSize: 0)
        func words(_ it: NSMenuItem) -> NSAttributedString {
            let base = NSMutableAttributedString(attributedString: it.attributedTitle ?? NSAttributedString(string: it.title))
            base.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: base.length)) { v, r, _ in
                if v == nil { base.addAttribute(.foregroundColor, value: it.isEnabled && (it.action != nil || it.view != nil) ? NSColor.labelColor : NSColor.secondaryLabelColor, range: r) }
            }
            base.enumerateAttribute(.font, in: NSRange(location: 0, length: base.length)) { v, r, _ in
                if v == nil { base.addAttribute(.font, value: font, range: r) }
            }
            return base
        }
        let width = max(300, items.map { ($0.view?.frame.width ?? words($0).size().width + 70 + CGFloat($0.indentationLevel) * 14) }.max() ?? 300) + 12
        let heights = items.map { $0.view?.frame.height ?? 24 }
        let height = heights.reduce(0, +) + 12
        let image = NSImage(size: NSSize(width: width, height: height), flipped: true) { _ in
            NSColor.windowBackgroundColor.setFill()
            NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: width, height: height), xRadius: 9, yRadius: 9).fill()
            var y: CGFloat = 6
            for (it, h) in zip(items, heights) {
                if let v = it.view {
                    v.frame = NSRect(x: 0, y: 0, width: width, height: h)
                    if let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                        v.cacheDisplay(in: v.bounds, to: rep)
                        rep.draw(in: NSRect(x: 0, y: y, width: width, height: h), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                    }
                } else {
                    let x = 24 + CGFloat(it.indentationLevel) * 14
                    if it.state == .on, let tick = Self.symbol("checkmark") {
                        tick.draw(in: NSRect(x: 8, y: y + (h - 12) / 2, width: 12, height: 12), from: .zero, operation: .sourceOver, fraction: 0.6, respectFlipped: true, hints: nil)
                    }
                    if let icon = it.image {
                        let s = icon.size, k = min(1, 16 / max(s.width, s.height))
                        icon.draw(in: NSRect(x: x + (18 - s.width * k) / 2, y: y + (h - s.height * k) / 2, width: s.width * k, height: s.height * k),
                                  from: .zero, operation: .sourceOver, fraction: it.isEnabled && it.action != nil ? 1 : 0.6, respectFlipped: true, hints: nil)
                    }
                    let w = words(it)
                    w.draw(at: NSPoint(x: x + 24, y: y + (h - w.size().height) / 2))
                }
                y += h
            }
            return true
        }
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("com.schabbauer.AMSLaunchMate", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width * 2), pixelsHigh: Int(height * 2), bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = NSSize(width: width, height: height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSApp.effectiveAppearance.performAsCurrentDrawingAppearance { image.draw(in: NSRect(x: 0, y: 0, width: width, height: height)) }
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent("menu.png"))
    }

    /// 0.50: Pause stops the clock of the running plan and makes its sound quiet; Go on runs the step again
    /// with what was left of it. A paused plan stays paused over a quit or restart.
    @objc private func togglePlanPause() {
        _ = checkPlan()   // the clock does not tick while the menu is open: move the plan to where it is now first
        guard let run = model.planRun else { return }
        let now = Date()
        let next = run.isPaused ? run.resumed(now: now) : run.paused(now: now)
        model.planRun = next
        PlanKeeper.save(next)
        applyQuiet(next, pausing: next.isPaused)
        updateCountdown()
        NSSound(named: next.isPaused ? "Pop" : "Glass")?.play()
        if bar.isOpen { bar.flash(next.isPaused ? "Plan paused" : "Plan goes on: \(next.step.name)") }
    }

    /// 0.50: the step that runs gets 5 more minutes (in this run only; the saved plan keeps its length).
    @objc private func morePlanMinutes(_ sender: Any?) {
        _ = checkPlan()   // as in togglePlanPause
        guard let run = model.planRun else { return }
        // The menu line named a step; if that step ended while the menu was open, nothing is added to another one.
        if let asked = (sender as? NSMenuItem)?.tag, asked != run.index { NSSound.beep(); return }
        guard let next = run.extended(by: 5, now: Date()) else { NSSound.beep(); return }
        model.planRun = next
        PlanKeeper.save(next)
        updateCountdown()
        if bar.isOpen { bar.flash("\(next.step.name): 5 more minutes") }
    }
    @objc private func planStepShown() {}

    private func stopPlan() {
        // 0.50: a paused plan's music is paused already; what plays now may be his own, so it is left alone.
        if model.planRun?.isPaused == true { Spotify.forget() } else { Spotify.pauseIfStartedByPlan() }   // 0.42
        pendingSpotify = nil   // 0.43
        BackgroundSound.playForPlan(nil, volume: 0)
        model.planRun = nil
        PlanKeeper.save(nil)
        updateCountdown()
    }

    /// Called every second: moves the plan on by the wall clock. True = something changed (the countdown restarted).
    private func checkPlan() -> Bool {
        guard let run = model.planRun else { return false }
        let a = run.advanced(to: Date())
        if a.finished { finishPlan(a.run); return true }
        if a.began.isEmpty, run.warningDue(now: Date()) {   // 0.39: one minute left of a step that wants it
            var w = run
            let m = w.giveWarning(now: Date()) ?? 1
            model.planRun = w
            PlanKeeper.save(w)
            NSSound(named: "Tink")?.play()
            if w.speak { Speaker.say(m == 1 ? "One minute left" : "\(m) minutes left") }
            return false
        }
        guard !a.began.isEmpty else { return false }
        model.planRun = a.run
        PlanKeeper.save(a.run)
        applyQuiet(a.run)   // 0.43
        announce(a.run)
        updateCountdown()
        splash(done: run.steps[max(0, (a.began.first ?? 1) - 1)], index: max(0, (a.began.first ?? 1) - 1), of: run.steps.count, next: a.run.step)
        return true
    }

    /// 0.48: the dark yellow splash when a step ends (names the next step).
    private var splashOn: Bool { (UserDefaults.standard.object(forKey: "stepSplash") as? Bool) ?? true }

    private func splash(done: TimerPlan.Step, index: Int, of count: Int, next: TimerPlan.Step?, extra: String = "") {
        guard splashOn, !AppModel.isDemo else { return }
        // 0.48.1: ONE dark yellow splash when a step is done; the next step is named on it.
        let line = !extra.isEmpty ? extra : next.map { "Next: \($0.name), \(TimerAsk.words($0.seconds))" } ?? "Step \(index + 1) of \(count)"
        stepSplash.show(.done, title: "\(done.name) is done", line: line, note: done.note, symbol: "checkmark.circle.fill")
    }

    private func finishPlan(_ run: PlanRun, note: String? = nil) {
        model.noteFinished(run)   // 0.39: counted, also when the last step was skipped
        if run.isPaused { Spotify.forget() } else { Spotify.pauseIfStartedByPlan() }   // 0.42; 0.50: see stopPlan
        pendingSpotify = nil   // 0.43
        BackgroundSound.playForPlan(nil, volume: 0)
        model.planRun = nil
        PlanKeeper.save(nil)
        updateCountdown()
        let week = PlanLog.words(model.doneThisWeek(run.planID))
        if note == nil, splashOn, !AppModel.isDemo, let last = run.steps.last {   // 0.48: the last step ends with the yellow splash too
            splash(done: last, index: run.steps.count - 1, of: run.steps.count, next: nil,
                   extra: "\(run.name) is finished. Done \(week).")
            return
        }
        timerDone.show(run.totalSeconds, note: note ?? "\(run.name) is done — " + (run.steps.count == 1 ? "its step" : run.steps.count == 2 ? "both steps" : "all \(run.steps.count) steps") + ". Done \(week).")
    }

    /// A new step: a sound, and its name and length said out loud (if the plan and Settings › The bar allow it).
    private func announce(_ run: PlanRun?) {
        guard let run else { return }
        NSSound(named: "Glass")?.play()
        if run.speak {
            let words = PlanRun.spoken(run.step)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { Speaker.say(words) }
        }
    }

    /// At start: a plan that was running comes back where the clock says it is now (silently);
    /// one that ended while the app was closed (less than 12 hours ago) shows the finished window.
    private func restorePlan() {
        guard let run = PlanKeeper.load() else { Spotify.forget(); BackgroundSound.playForPlan(nil, volume: 0); pendingSpotify = nil; return }   // 0.42: no plan, no plan music or sound
        let a = run.advanced(to: Date())
        if a.finished {
            // 0.42: its music may still play — pause it if the plan ended lately, else it may be his own by now.
            if Date().timeIntervalSince(a.run.stepEnd) < TimerKeeping.tellWithin { Spotify.pauseIfStartedByPlan() } else { Spotify.forget() }
            BackgroundSound.playForPlan(nil, volume: 0)   // its sound ended with the app; forget it
            pendingSpotify = nil
            model.noteFinished(a.run, at: a.run.stepEnd)
            PlanKeeper.save(nil)
            if Date().timeIntervalSince(a.run.stepEnd) < TimerKeeping.tellWithin {
                timerDone.show(run.totalSeconds, note: TimerKeeping.endedLine(a.run.stepEnd))
            }
            return
        }
        model.planRun = a.run
        PlanKeeper.save(a.run)
        updateCountdown()
        // 0.42: its background sound stopped with the app — it comes back (Spotify kept playing by itself).
        // Taken from this Mac's settings, so it does not wait for iCloud to read the plans.
        BackgroundSound.onLost = { [weak self] in self?.musicProblem("Sound: the sound stopped and could not start again") }
        // 0.43: in a break it stays quiet (and Spotify paused) until the next step; else the sound and Spotify play on.
        if AppModel.isDemo {}
        else if a.run.quietNow || a.run.isPaused {   // 0.50: a paused plan comes back paused and quiet
            if let k = BackgroundSound.keptSound { BackgroundSound.playForPlan(k.id, volume: k.volume, quiet: true) }
            if a.run.quietNow { Spotify.hush() }   // 0.50: a plan paused by hand keeps Spotify as it was at Pause
        } else {
            if !BackgroundSound.resumeForPlan() { musicProblem("Sound: the Mac has no sound output right now") }
            if let uri = pendingSpotify { pendingSpotify = nil; Spotify.play(uri) { [weak self] why in self?.musicProblem(why) } }
            else { Spotify.unhush() }
        }
    }

    /// 0.19: timers kept in timers.json come back at start; one that ended while the app was closed (less than
    /// 12 hours ago) shows the finished window with a line saying when.
    private func restoreSavedTimers() {
        let r = TimerKeeping.restore(TimerKeeper.load(), now: Date())
        for t in r.running { model.timers.append((t.id, t.end)); timerLengths[t.id] = t.length }
        if let last = r.ended.last { timerDone.show(last.length, note: TimerKeeping.endedLine(last.end)) }
        if !r.ended.isEmpty || !r.dropped.isEmpty { TimerKeeper.save(model.timers, timerLengths) }
        updateCountdown()
    }

    /// One thing with all collected files; the collection is empty afterwards.
    private func perform(_ action: FileCollection.Action) {
        let urls = model.collection.paths.map { URL(fileURLWithPath: $0) }
        model.collection.empty()
        switch action {
        case .open:
            bar.close()
            urls.forEach { NSWorkspace.shared.open($0) }
        case .show:
            bar.close()
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        case .copyFiles:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.writeObjects(urls as [NSURL])
            bar.flash("Copied")
        case .copyPaths:
            copy(urls.map(\.path).joined(separator: "\n"))
            bar.flash("Copied")
        case .empty:
            bar.flash("Emptied")
        }
    }

    static func open(_ link: Link, speak: Bool = true) {
        if speak { Speaker.say(link.say) }
        switch link.kind {
        case .folderOrFile:
            NSWorkspace.shared.open(URL(fileURLWithPath: (link.target as NSString).expandingTildeInPath))
        case .web, .appPage:
            if let url = URL(string: link.target.trimmingCharacters(in: .whitespaces)) { openLink(url) }
        }
    }

    /// Opens a web or app link; a Hand Over capture link opens behind, so an open pop-up menu stays in the picture (0.19.2).
    /// 0.39: the app's own links (amslaunch://…) from a key are handled here, never handed to another copy of the app.
    static var ownLink: ((String) -> Void)?

    static func openLink(_ url: URL) {
        if url.scheme?.lowercased() == "amslaunch", let own = ownLink { own(url.absoluteString); return }
        guard QuietLink.staysBehind(url.absoluteString) else { NSWorkspace.shared.open(url); return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.open(url, configuration: config) { _, _ in }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// The clipboard is only read when the snippet asks for it.
    private func clipboardText(for text: String) -> String {
        text.contains("{clipboard") ? (NSPasteboard.general.string(forType: .string) ?? "") : ""
    }

    // MARK: Snippets

    private func expand(_ hit: Expander.Hit) {
        guard let snippet = model.library.snippets.first(where: { $0.id == hit.snippetID }) else { return }
        guard Permission.typing.isGiven else {
            // Without the permission nothing can be taken away or typed: say so once, change nothing.
            if !askedForTyping { askedForTyping = true; openSettings(page: "permissions") }
            return
        }
        model.notePick("snippet:\(snippet.id)")
        type(snippet, erase: hit.erase)
    }

    private func type(_ snippet: Snippet, erase: Int) {
        let fields = Placeholders.fields(in: snippet.text)
        if fields.isEmpty {
            finishTyping(snippet, answers: [:], erase: erase)
            return
        }
        // A fill-in snippet: the keyword goes first, then the small window asks, then the text is typed.
        if erase > 0 { Typist.type(Rendered(text: ""), erase: erase) }
        fillIn.ask(title: snippet.name, fields: fields) { [weak self] answers in
            guard let answers else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self?.finishTyping(snippet, answers: answers, erase: 0) }
        }
    }

    private func finishTyping(_ snippet: Snippet, answers: [String: String], erase: Int) {
        let rendered = Placeholders.render(snippet.text, clipboard: clipboardText(for: snippet.text), answers: answers)
        tap.forgetTyped()
        let typedOK = Typist.type(rendered, erase: erase)
        if typedOK { Speaker.say(snippet.say) }
        if !typedOK, !askedForTyping {
            askedForTyping = true
            openSettings(page: "permissions")
        }
        // Typed by its keyword: Backspace as the very next key brings the keyword back (0.19).
        if typedOK, erase > 0, let typed = model.library.typedKeyword(of: snippet) {
            tap.rememberExpansion(UndoExpansion.memory(typed: typed, snippetText: snippet.text, rendered: rendered, byKeyword: true))
        }
    }

    // MARK: Ready-made actions (0.2)

    private func perform(_ action: MacAction) {
        switch action.does {
        case .open(let link):
            bar.close()
            if let url = URL(string: link) { NSWorkspace.shared.open(url) }
        case .dayNight:
            bar.close()
            DispatchQueue.global(qos: .userInitiated).async { DayNight.toggle() }
        case .newSnippetFromMarked:
            newSnippetFromMarked()
        case .battery:
            bar.retype("battery")
        case .openSettings:
            bar.close()
            openSettings(page: nil)
        case .speedTest:
            openSpeedWindow()
        case .fanFull(let seconds):
            bar.close()
            askFanMenu(full: seconds)
        case .handOverCapture(let link):
            if HandOverApp.status == .notInstalled { NSSound.beep(); return }
            bar.close()
            askHandOver(link: link)
        case .handOverOpen:
            if HandOverApp.status == .notInstalled { NSSound.beep(); return }
            bar.close()
            askHandOver(link: nil)
        case .iPadScreen(let on):
            busy(on ? "Starting the iPad screen…" : "Stopping the iPad screen…")
            if AppModel.isDemo { answer(true, on ? "iPad is your second screen" : "iPad is an iPad again"); return }
            if on {
                // 0.29: also the way back from mirroring.
                SidecarIO.ensureOn { [weak self] ok, words in
                    guard ok else { self?.answer(false, words); return }
                    self?.answer(SidecarIO.mirror(false), "The iPad is your second screen", else: "Could not stop the mirroring")
                    SidecarIO.keepExtended(left: nil)
                }
            } else {
                SidecarIO.set(on: false) { [weak self] ok, words in self?.answer(ok, words) }
            }
        case .iPadMirror:
            busy("The iPad takes the Mac screen…")
            if AppModel.isDemo { answer(true, "The iPad shows the Mac screen"); return }
            SidecarIO.ensureOn { [weak self] ok, words in
                guard ok else { self?.answer(false, words); return }
                self?.answer(SidecarIO.mirror(true), "The iPad shows the Mac screen", else: "Could not mirror the screen")
            }
        case .iPadSide(let left):
            busy("Placing the iPad screen…")
            if AppModel.isDemo { answer(true, left ? "iPad screen is left of the Mac" : "iPad screen is right of the Mac"); return }
            SidecarIO.ensureOn { [weak self] ok, words in
                guard ok else { self?.answer(false, words); return }
                self?.answer(SidecarIO.place(left: left), left ? "iPad screen is left of the Mac" : "iPad screen is right of the Mac",
                             else: "Could not move the iPad screen")
            }
        case .iPadWindow:
            let front = NSWorkspace.shared.frontmostApplication
            guard let front, front.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
                bar.flash("No window to move — click a window first", tone: .warn); return
            }
            busy("Moving the window to the iPad…")
            if AppModel.isDemo { answer(true, "Window is on the iPad"); return }
            SidecarIO.ensureOn { [weak self] ok, words in
                guard ok else { self?.answer(false, words); return }
                _ = SidecarIO.mirror(false)
                // A just-made screen needs a moment before windows can go there.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    self?.answer(SidecarIO.moveWindows(pid: front.processIdentifier, onlyFront: true),
                                 "\(front.localizedName ?? "The window") is on the iPad",
                                 else: "Could not move the window — Settings › Permissions: Accessibility")
                }
            }
        }
    }

    // MARK: 0.29 — iPad, brightness and desk answers in the bar

    private func busy(_ words: String) {
        bar.state.noteTone = .busy
        bar.state.note = words
    }

    /// The bar says how it went; when the bar is gone a failure still beeps (never silent).
    private func answer(_ ok: Bool, _ words: String, else failed: String? = nil) {
        let text = ok ? words : (failed ?? words)
        if bar.isOpen { bar.flash(text, tone: ok ? .good : .warn) } else if !ok { NSSound.beep() }
        updateIPadMark()
    }

    func setBrightness(_ percent: Int) {
        if AppModel.isDemo { bar.flash("Brightness \(percent) %"); return }
        answer(ScreenBrightness.set(percent), "Brightness \(percent) %", else: "This Mac did not let the brightness change")
    }

    /// Runs a desk setup in order: iPad, side, brightness, apps, then the iPad apps' windows.
    func runDesk(_ desk: DeskSetup) {
        busy("Setting up \(desk.title)…")
        if AppModel.isDemo { answer(true, "\(desk.title) is ready"); return }
        var problems: [String] = []
        func screens(then next: @escaping () -> Void) {
            switch desk.iPad {
            case .leave: next()
            case .off:
                if !SidecarIO.isOn { next(); return }
                SidecarIO.set(on: false) { ok, words in if !ok { problems.append(words) }; next() }
            case .mirrored, .extended:
                SidecarIO.ensureOn { ok, words in
                    if !ok { problems.append(words); next(); return }
                    if desk.iPad == .mirrored {
                        if !SidecarIO.mirror(true) { problems.append("could not mirror") }
                    } else {
                        if !SidecarIO.mirror(false) { problems.append("could not stop mirroring") }
                        if desk.side != .leave, !SidecarIO.place(left: desk.side == .left) { problems.append("could not place the iPad") }
                        SidecarIO.keepExtended(left: desk.side == .leave ? nil : desk.side == .left)
                    }
                    next()
                }
            }
        }
        screens { [weak self] in
            guard let self else { return }
            if let b = desk.brightness, !ScreenBrightness.set(b) { problems.append("brightness") }
            let extended = desk.iPad == .extended
            let waitApps = desk.apps.filter { $0.needsWindow(iPadExtended: extended) && ($0.path as NSString).lastPathComponent != "AMS Launch Mate.app" }
            if !waitApps.isEmpty, !AXIsProcessTrusted() { problems.append("windows need Accessibility (Settings › Permissions)") }
            var waiting = AXIsProcessTrusted() ? waitApps.count : 0
            var finished = false
            let finish = { [weak self] in
                guard let self, !finished else { return }
                finished = true
                self.answer(problems.isEmpty, "\(desk.title) is ready",
                            else: "\(desk.title): " + problems.joined(separator: ", "))
            }
            func oneDone() { waiting -= 1; if waiting <= 0 { finish() } }
            for app in desk.apps where (app.path as NSString).lastPathComponent != "AMS Launch Mate.app" {   // 0.30.1
                let waits = waiting > 0 && waitApps.contains(app)
                guard FileManager.default.fileExists(atPath: app.path) else {
                    problems.append("\(app.name) is not on this Mac")
                    if waits { oneDone() }
                    continue
                }
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: app.path), configuration: NSWorkspace.OpenConfiguration()) { running, _ in
                    guard waits else { return }
                    DispatchQueue.main.async {
                        guard let pid = running?.processIdentifier else { problems.append("\(app.name) did not open"); oneDone(); return }
                        let toPad = app.onIPad && extended
                        // Wait up to 10 s for its window, then put it in place.
                        var tries = 0
                        func put() {
                            if Self.putWindow(app, pid: pid, onIPad: toPad) { oneDone(); return }
                            tries += 1
                            if tries > 20 { problems.append("\(app.name) had no window"); oneDone(); return }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: put)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: put)
                    }
                }
            }
            if waiting <= 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { finish() } }
        }
    }

    /// 0.30: one app's windows to its screen and place. iPad + "Where it opens" = top left of the iPad, shrunk to fit (as 0.29).
    nonisolated private static func putWindow(_ app: DeskSetup.App, pid: pid_t, onIPad: Bool) -> Bool {
        if app.place == .leave { return onIPad ? SidecarIO.moveWindows(pid: pid, onlyFront: false) : true }
        guard let screen = WindowPlacer.screen(iPad: onIPad),
              let rect = app.place.rect(in: screen.visibleFrame, remembered: app.frame) else { return false }
        return WindowPlacer.place(pid: pid, at: rect)
    }

    /// AMS Hand Over Mac (0.18). Capture lines: their link amshandover://capture/area, /window, /full, /text or /repeat (from its 0.20); an older
    /// copy does not know the link, so it is only opened. Open: the app by its bundle id; a running one
    /// shows its window. Not installed: nothing happens, no error box (as with AMS Fan Menu).
    private func askHandOver(link: String?) {
        let ws = NSWorkspace.shared
        if let link, let url = URL(string: link), ws.urlForApplication(toOpen: url) != nil {
            AppDelegate.openLink(url)
            return
        }
        if let url = ws.urlForApplication(withBundleIdentifier: "com.schabbauer.AMSHandOverMac") {
            ws.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
        }
    }

    /// AMS Fan Menu takes a wish from outside ("full:60" = full speed for 60 s, then Automatic).
    /// If it is not running it is opened first and asked a moment later.
    private func askFanMenu(full seconds: Int) {
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.schabbauer.AMSFanMenu").isEmpty
        func send() {
            DistributedNotificationCenter.default().postNotificationName(
                Notification.Name("com.schabbauer.AMSFanMenu.choose"), object: "full:\(seconds)",
                userInfo: nil, deliverImmediately: true)
        }
        if running { send(); return }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.schabbauer.AMSFanMenu") {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { send() }
            }
        }
    }

    private let speedWindow = SpeedWindowController()

    /// The Speed window (0.15): the numbers and live graphs. Opens with a test when there is none yet.
    private func openSpeedWindow() {
        bar.close()
        speedWindow.show(model: model) { [weak self] in self?.runSpeedTest() }
        if model.speed == nil, !model.speedRunning { runSpeedTest() }
    }

    /// About 20 seconds; the window shows "Testing…" and then the numbers.
    private func runSpeedTest() {
        guard !model.speedRunning else { return }
        model.speedRunning = true
        let demo = AppModel.isDemo
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = demo ? SpeedResult(downMbit: 245, upMbit: 38.4, responsiveness: "High") : SpeedTester.run()
            DispatchQueue.main.async {
                guard let self else { return }
                if let result {
                    self.model.speed = (result, Date())
                    let entry = SpeedLogEntry(at: Date(), downMbit: result.downMbit, upMbit: result.upMbit, responsiveness: result.responsiveness)
                    self.model.speedLog = SpeedLog.adding(entry, to: self.model.speedLog)
                    // What the Mac was connected to: read now (about 10 seconds), filled into the same line.
                    Task.detached {
                        let full = SpeedLogging.describe(entry, demo: demo)
                        await MainActor.run {
                            if let i = self.model.speedLog.firstIndex(where: { $0.id == entry.id }) {
                                var keep = full; keep.comment = self.model.speedLog[i].comment
                                if !self.model.speedLog[i].place.isEmpty { keep.place = self.model.speedLog[i].place }
                                self.model.speedLog[i] = keep
                            }
                        }
                    }
                }
                self.model.speedRunning = false
                // 0.16.2: a sound when the test is over (Ping = done, Basso = it did not work).
                if (UserDefaults.standard.object(forKey: "speedSound") as? Bool) ?? true { NSSound(named: result == nil ? "Basso" : "Ping")?.play() }
            }
        }
    }

    // MARK: Mac commands

    private func perform(_ command: Command) {
        switch command {
        case .settings: openSettings(page: nil)
        case .card: showCard()
        case .sleep:
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            task.arguments = ["sleepnow"]
            try? task.run()
        case .lock:
            // ⌃ ⌘ Q, the Mac's own "Lock Screen" key.
            guard Permission.typing.isGiven else { openSettings(page: "permissions"); return }
            let source = CGEventSource(stateID: .combinedSessionState)
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_Q), keyDown: down)
                event?.flags = [.maskCommand, .maskControl]
                event?.setIntegerValueField(.eventSourceUserData, value: Typist.mark)
                event?.post(tap: .cghidEventTap)
            }
        case .emptyBin:
            guard confirm("Empty the Bin?", "Everything in the Bin is deleted for good. This cannot be undone.", button: "Empty the Bin") else { return }
            var error: NSDictionary?
            NSAppleScript(source: "tell application \"Finder\" to empty trash")?.executeAndReturnError(&error)
        case .quitAll:
            guard confirm("Quit all apps?", "Every open app is asked to quit. Apps with unsaved work ask you first.", button: "Quit all apps") else { return }
            let me = Bundle.main.bundleIdentifier
            for app in NSWorkspace.shared.runningApplications
            where app.activationPolicy == .regular && app.bundleIdentifier != me && app.bundleIdentifier != "com.apple.finder" {
                app.terminate()
            }
        }
    }

    private func confirm(_ title: String, _ text: String, button: String) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    // MARK: Links for checks and pictures: amslaunch://bar?q=re | close | look/slim | day | night | system | page/<name> | windows | run/<n>

    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue else { return }
        handleLink(s)
    }

    private func handleLink(_ s: String) {
        guard let url = URLComponents(string: s), let host = url.host else { return }
        let part = url.path.split(separator: "/").first.map(String.init)
        switch host {
        case "bar": bar.open(typed: url.queryItems?.first { $0.name == "q" }?.value ?? "")
        case "close": bar.close()
        case "timer":   // check link: amslaunch://timer?s=8 starts a timer of 8 seconds
            if let v = url.queryItems?.first(where: { $0.name == "s" })?.value, let n = Int(v) { startTimer(n) }
        case "settings": openSettings(page: nil)
        case "page": openSettings(page: part)
        case "look":
            if let look = part.flatMap(BarLook.init(rawValue:)) { model.look = look; bar.lookChanged() }
        case "day", "night", "system":
            NSApp.appearance = host == "day" ? NSAppearance(named: .aqua) : host == "night" ? NSAppearance(named: .darkAqua) : nil
        case "new-snippet":   // from PopClip or AMS Text Mate: amslaunch://new-snippet?text=…
            openNewSnippet(text: url.queryItems?.first { $0.name == "text" }?.value ?? "",
                           keyword: url.queryItems?.first { $0.name == "keyword" }?.value ?? "")
        case "hyperkey" where AppModel.testFolder != nil:
            // For checks, in a test copy only: presses Caps Lock as it arrives (F18) —
            // hyperkey/hold?code=8 (with a key) | hyperkey/tap | hyperkey/alone (held 2.5 s).
            let code = Int(url.queryItems?.first { $0.name == "code" }?.value ?? "") ?? 8
            let mode = part ?? "tap"
            DispatchQueue.global().async {
                func key(_ c: Int, _ down: Bool) {
                    let e = CGEvent(keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: CGKeyCode(c), keyDown: down)
                    e?.flags = []
                    e?.post(tap: .cghidEventTap)
                    usleep(40_000)
                }
                key(kVK_F18, true)
                switch mode {
                case "hold": key(code, true); key(code, false)
                case "alone": usleep(2_500_000)
                default: usleep(60_000)
                }
                key(kVK_F18, false)
            }
        case "snippetsearch" where AppModel.testFolder != nil:   // check link (0.37): amslaunch://snippetsearch?q=ss fills Settings › Snippets search
            openSettings(page: "snippets")
            let q = url.queryItems?.first { $0.name == "q" }?.value ?? ""
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { NotificationCenter.default.post(name: Notification.Name("setSnippetSearch"), object: q) }
        case "numberkey" where AppModel.testFolder != nil:   // check link (0.37): amslaunch://numberkey/2 = ⌘2 in Settings
            NotificationCenter.default.post(name: Notification.Name("numberKey"), object: Int(part ?? "") ?? 0)
        case "newitem":   // for pictures: the New button of the Settings page on screen (as N)
            NotificationCenter.default.post(name: Notification.Name("newItem"), object: nil)
        case "newkey":   // for pictures: the editor for a new key
            openSettings(page: "keys")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { NotificationCenter.default.post(name: Notification.Name("newKey"), object: nil) }
        case "splash":   // check link (0.48.1): amslaunch://splash/done shows the dark yellow splash
            stepSplash.show(.done, title: "Work is done", line: "Next: Pause, 5 minutes", note: "Stand up and drink some water", symbol: "checkmark.circle.fill")
        case "timer": startTimer(Int(part ?? "") ?? 15)   // check link (0.26.1): amslaunch://timer/15 starts a 15 s timer
        case "plan":   // 0.38 check link; 0.39 for keys too: plan/<id or name> | plan/start (first plan) | plan/skip | plan/stop | plan/edit
            switch part {
            case "skip": skipPlanStep()
            case "stop": stopPlan()
            case "pause": togglePlanPause()   // 0.50: Pause, or Go on when it is paused
            case "more": morePlanMinutes(nil)    // 0.50: 5 more minutes for the step that runs
            case "edit":
                openSettings(page: "plans")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { NotificationCenter.default.post(name: Notification.Name("editFirstPlan"), object: nil) }
            case "start", nil: if let p = model.library.activePlans.first { startPlan(p) }
            case "check-menu": if AppModel.isDemo { menuSketch() }   // 0.50, test copies: the plan's part of the rocket menu as a picture
            case "check-hover": if AppModel.isDemo { NotificationCenter.default.post(name: Notification.Name("planCheckHover"), object: nil) }   // 0.50, test copies
            case "check-menurow":   // 0.49.1, test copies only: the rocket menu's running-step bar as a picture in Caches
                guard AppModel.isDemo else { break }
                let row = RunningStepRow(colour: Palette.nsColour(named: "green") ?? .systemGreen, symbol: "laptopcomputer", words: "Work · 15 min — now")
                row.frame.size.width = 330
                if let rep = row.bitmapImageRepForCachingDisplay(in: row.bounds) {
                    row.cacheDisplay(in: row.bounds, to: rep)
                    let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("com.schabbauer.AMSLaunchMate", isDirectory: true)
                    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                    try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent("menurow.png"))
                }
            case .some(let c) where c.hasPrefix("check-"):   // 0.49, test copies only: plan/check-info | -takeout | -takeout2 | -note | -copy | -add
                NotificationCenter.default.post(name: Notification.Name("planCheck"), object: String(c.dropFirst(6)))
            default:
                let wanted = url.path.hasPrefix("/") ? String(url.path.dropFirst()) : url.path   // already decoded, slashes kept
                if let p = model.library.activePlans.first(where: { $0.id == wanted || Match.plain($0.name) == Match.plain(wanted) }) { startPlan(p) }
                else { NSSound.beep(); bar.open(typed: "plan") }   // not silent: the bar shows the plans there are
            }
        case "speedwindow": openSpeedWindow()   // check link: opens the Speed window
        case "speedexport": model.exportSpeedLog()   // check link: same as the Export all to iCloud button
        case "card": if part == "close" { card.hide() } else { card.show(sticky: true) }
        case "snippets": bar.open(snippetsOnly: true)
        case "lastfiles":   // for pictures: the last files of the first app that fits ?q=
            let q = Match.plain(url.queryItems?.first { $0.name == "q" }?.value ?? "")
            bar.open()
            if let app = model.apps.first(where: { Match.plain($0.name).hasPrefix(q) }) { bar.showLastFiles(of: app) }
        case "collect":   // for pictures and checks: puts a file in the collection
            if let path = url.queryItems?.first(where: { $0.name == "path" })?.value { model.collection.toggle(path) }
        case "key":   // for checks: the chosen line's keys — key/tab | key/look | key/collect | key/back | key/settings
            bar.press(part ?? "")
        case "fillin":   // for pictures: the fill-in window of the first fill-in snippet
            if let s = model.library.activeSnippets.first(where: { !Placeholders.fields(in: $0.text).isEmpty }) {
                fillIn.ask(title: s.name, fields: Placeholders.fields(in: s.text)) { _ in }
            }
        case "closekey":   // for checks (0.19.1): a ⌘W key event sent through the app, the way the keyboard sends it —
            // to the window that has the keyboard, else to the open Settings window.
            if let w = NSApp.keyWindow ?? (settingsWindow?.isVisible == true ? settingsWindow : nil),
               let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber,
                                        context: nil, characters: "w", charactersIgnoringModifiers: "w",
                                        isARepeat: false, keyCode: UInt16(kVK_ANSI_W)) {
                NSApp.sendEvent(e)
            }
        case "windows":   // for pictures: the window numbers, for the Mac's own screen capture
            let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("com.schabbauer.AMSLaunchMate", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var lines: [String] = []
            if let n = bar.windowNumber { lines.append("bar=\(n)") }
            if let n = fillIn.windowNumber { lines.append("fillin=\(n)") }
            if let n = card.windowNumber { lines.append("card=\(n)") }
            lines.append("hyper=\(hyperTap.isRunning ? "watching" : "off")")
            if let w = settingsWindow, w.isVisible { lines.append("settings=\(w.windowNumber)") }
            try? lines.joined(separator: "\n").write(to: dir.appendingPathComponent("windows.txt"), atomically: true, encoding: .utf8)
        default: break
        }
    }
}

/// 0.49.1: the step that runs now, in the rocket's menu — a full-colour bar across the menu with ▶, the step's
/// icon and white bold words. Drawn by hand: a menu line of its own view gets no colours from the menu.
final class RunningStepRow: NSView {
    private let colour: NSColor
    private let symbol: String
    private let words: NSAttributedString
    private let paused: Bool

    init(colour: NSColor, symbol: String, words: String, paused: Bool = false) {
        self.colour = colour; self.symbol = symbol; self.paused = paused
        self.words = NSAttributedString(string: words, attributes: [
            .font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize), .foregroundColor: NSColor.white])
        // Wide enough for its words; the menu stretches it to its own width.
        super.init(frame: NSRect(x: 0, y: 0, width: self.words.size().width + 92, height: 30))
        autoresizingMask = [.width]
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel((paused ? "Paused: " : "Running now: ") + words)
    }
    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let bar = bounds.insetBy(dx: 6, dy: 2)
        // Always the day colour: the night colours are light, and white words on them are hard to read.
        var fill = colour
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance { fill = colour.usingColorSpace(.sRGB) ?? colour }
        fill.setFill()
        NSBezierPath(roundedRect: bar, xRadius: 7, yRadius: 7).fill()
        var x = bar.minX + 12
        for name in [paused ? "pause.fill" : "play.fill", symbol] {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .bold).applying(.init(paletteColors: [.white]))
            if let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config) {
                let size = image.size
                image.draw(in: NSRect(x: x + (20 - size.width) / 2, y: bar.midY - size.height / 2, width: size.width, height: size.height))
            }
            x += 26
        }
        let size = words.size()
        words.draw(at: NSPoint(x: x + 2, y: bar.midY - size.height / 2))
    }
}


/// 0.50: the running plan as one coloured bar in the rocket's menu, right under its head line — each step as wide
/// as its minutes (`TimerPlan.barParts`, as in the plan window), the steps already done pale, and a mark where
/// the plan is now.
final class PlanBarRow: NSView {
    private let steps: [TimerPlan.Step]
    private let index: Int
    private let share: Double

    init(steps: [TimerPlan.Step], index: Int, share: Double) {
        self.steps = steps; self.index = index; self.share = min(1, max(0, share))
        super.init(frame: NSRect(x: 0, y: 0, width: 260, height: 20))
        autoresizingMask = [.width]
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel("Step \(min(index, max(0, steps.count - 1)) + 1) of \(steps.count), \(Int((self.share * 100).rounded())) percent of the plan done")
    }
    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let bar = NSRect(x: 14, y: bounds.midY - 4, width: max(10, bounds.width - 28), height: 8)
        let parts = TimerPlan.barParts(steps, width: Double(bar.width), gap: 2, least: 3)
        var x = bar.minX
        for (i, w) in parts.enumerated() {
            let colour = Palette.nsColour(named: steps[i].colour) ?? NSColor.controlAccentColor
            colour.withAlphaComponent(i < index ? 0.3 : 1).setFill()
            NSBezierPath(roundedRect: NSRect(x: x, y: bar.minY, width: CGFloat(w), height: bar.height), xRadius: 2.5, yRadius: 2.5).fill()
            x += CGFloat(w) + 2
        }
        // The mark: a thin upright line in the text colour, a little taller than the bar.
        let at = bar.minX + CGFloat(share) * bar.width
        let mark = NSRect(x: min(bar.maxX - 3, max(bar.minX, at - 1.5)), y: bar.minY - 4, width: 3, height: bar.height + 8)
        NSColor.labelColor.setFill()
        NSBezierPath(roundedRect: mark, xRadius: 1.5, yRadius: 1.5).fill()
    }
}
