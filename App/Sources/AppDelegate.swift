import SwiftUI
import AppKit
import Carbon.HIToolbox
import ServiceManagement
import LaunchCore

@main
struct AMSLaunchMateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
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
    private var stopSignal: DispatchSourceSignal?
    private var bar: BarController!
    private let fillIn = FillInController()
    private let tap = KeyTap()
    private var watch: Timer?
    private var askedForTyping = false

    override init() { super.init(); AppDelegate.shared = self }

    func applicationDidFinishLaunching(_ note: Notification) {
        let testing = AppModel.testFolder != nil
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
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.autosaveName = "launchMate"
        statusItem.button?.image = Self.symbol("sparkle.magnifyingglass")
        statusItem.button?.setAccessibilityLabel("AMS Launch Mate")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        bar = BarController(model: model)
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
        tap.setKeywords(from: model.library)
        model.onLibraryChange = { [weak self] in
            guard let self else { return }
            self.tap.setKeywords(from: self.model.library)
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
        if tap.start() { return }
        watch = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self else { return }
                self.model.retrySave()
                if self.tap.start() { timer.invalidate(); self.watch = nil }
            }
        }
    }

    var keysAreWatched: Bool { tap.isRunning }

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
        if AppModel.testFolder == nil, !(Permission.keys.isGiven && Permission.typing.isGiven) {
            menu.addItem(item("Allow keys and typing…", #selector(openPermissions), symbol: "exclamationmark.triangle"))
            menu.addItem(.separator())
        }
        let open = item("Open the bar", #selector(toggleBar), symbol: "magnifyingglass")
        open.toolTip = "Or tap ⌘ twice"
        menu.addItem(open)
        menu.addItem(item("New snippet…", #selector(newSnippet), symbol: "plus"))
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
    @objc private func openSettingsFromMenu() { openSettings(page: nil) }
    @objc private func openPermissions() { openSettings(page: "permissions") }
    @objc private func openGuide() { openSettings(page: "guide") }
    @objc private func newSnippet() { openSettings(page: "snippets") }
    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: Windows

    /// The app is opened again while it runs (its name typed in Alfred or Spotlight, a double click in
    /// Finder): it has no Dock icon and no window of its own, so it shows its settings window —
    /// on the Permissions page while the Mac has not allowed keys and typing yet.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        let allowed = Permission.keys.isGiven && Permission.typing.isGiven
        openSettings(page: allowed || AppModel.testFolder != nil ? nil : "permissions")
        return false
    }

    func openSettings(page: String?) {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            w.title = "AMS Launch Mate"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        bar.close()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
        if let page {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                NotificationCenter.default.post(name: Notification.Name("showPage"), object: page)
            }
        }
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
        model.notePick(line.id)
        switch line.kind {
        case .app:
            guard let app = model.app(for: line) else { return }
            let url = URL(fileURLWithPath: app.path)
            bar.close()
            if alt { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            else { NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) }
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
        case .command:
            bar.close()
            if let command = Command(rawValue: String(line.id.dropFirst("command:".count))) { perform(command) }
        case .answer:
            copy(line.title)
            bar.flash("Copied")
        }
    }

    static func open(_ link: Link) {
        switch link.kind {
        case .folderOrFile:
            NSWorkspace.shared.open(URL(fileURLWithPath: (link.target as NSString).expandingTildeInPath))
        case .web, .appPage:
            if let url = URL(string: link.target.trimmingCharacters(in: .whitespaces)) { NSWorkspace.shared.open(url) }
        }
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
        if !Typist.type(rendered, erase: erase), !askedForTyping {
            askedForTyping = true
            openSettings(page: "permissions")
        }
    }

    // MARK: Mac commands

    private func perform(_ command: Command) {
        switch command {
        case .settings: openSettings(page: nil)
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
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URLComponents(string: s), let host = url.host else { return }
        let part = url.path.split(separator: "/").first.map(String.init)
        switch host {
        case "bar": bar.open(typed: url.queryItems?.first { $0.name == "q" }?.value ?? "")
        case "close": bar.close()
        case "settings": openSettings(page: nil)
        case "page": openSettings(page: part)
        case "look":
            if let look = part.flatMap(BarLook.init(rawValue:)) { model.look = look; bar.lookChanged() }
        case "day", "night", "system":
            NSApp.appearance = host == "day" ? NSAppearance(named: .aqua) : host == "night" ? NSAppearance(named: .darkAqua) : nil
        case "fillin":   // for pictures: the fill-in window of the first fill-in snippet
            if let s = model.library.activeSnippets.first(where: { !Placeholders.fields(in: $0.text).isEmpty }) {
                fillIn.ask(title: s.name, fields: Placeholders.fields(in: s.text)) { _ in }
            }
        case "windows":   // for pictures: the window numbers, for the Mac's own screen capture
            let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("com.schabbauer.AMSLaunchMate", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var lines: [String] = []
            if let n = bar.windowNumber { lines.append("bar=\(n)") }
            if let n = fillIn.windowNumber { lines.append("fillin=\(n)") }
            if let w = settingsWindow, w.isVisible { lines.append("settings=\(w.windowNumber)") }
            try? lines.joined(separator: "\n").write(to: dir.appendingPathComponent("windows.txt"), atomically: true, encoding: .utf8)
        default: break
        }
    }
}
