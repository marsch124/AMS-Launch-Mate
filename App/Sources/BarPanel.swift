import SwiftUI
import AppKit
import Carbon.HIToolbox
import LaunchCore
import Combine

/// A window that takes the keyboard without bringing the app to the front, so the app the user was in stays
/// in front (and gets the snippet's text afterwards).
final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    static func make() -> FloatingPanel {
        let panel = FloatingPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                                  backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        return panel
    }

    /// Sets the size, keeping the top edge where it is and the middle on `centre`.
    func place(width: CGFloat, height: CGFloat, top: CGFloat, centre: CGFloat) {
        setFrame(NSRect(x: centre - width / 2, y: top - height, width: width, height: height), display: true)
    }
}

/// What the bar shows right now.
@MainActor
final class BarState: ObservableObject {
    @Published var typed = ""
    @Published var lines: [Candidate] = []
    @Published var selected = 0
    /// A short word in the top right corner: "Copied".
    @Published var note: String?
    /// How the note looks: green tick, grey while it goes on, amber when it did not work (0.19).
    @Published var noteTone: BarNoteTone = .good
    /// Counts up each time the bar opens, so the text field takes the keyboard again.
    @Published var opened = 0
    /// The snippet picker: only snippets are found.
    @Published var snippetsOnly = false
    /// The bar shows this app's last files.
    @Published var lastFilesOf: AppEntry?
    /// "↑ last: invoice 2026" while ↑ can bring back the last text (0.19).
    @Published var recallHint: String?
}

@MainActor
final class BarController: NSObject, NSWindowDelegate {
    private let model: AppModel
    let state = BarState()
    private var panel: FloatingPanel?
    private var keys: Any?
    private var height: CGFloat = 52
    private var top: CGFloat = 0
    private var centre: CGFloat = 0
    /// What a line does: (line, the ⌘ key was held).
    var onRun: ((Candidate, Bool) -> Void)?
    /// For pictures: the bar stays open when another window is clicked.
    var staysOpen = false
    /// "Look at it": the Mac's Quick Look window.
    private let looker = Looker()
    /// The app that was in front before a look, so it gets the keyboard back.
    private var frontBefore: NSRunningApplication?
    /// An arrow key was used since the bar opened (then ↑ only moves) (0.19).
    private var arrowUsed = false
    /// The text of the field at a pick or Esc, kept as "last time" when the bar closes (0.19).
    private var pendingText: String?

    private var watching: [AnyCancellable] = []
    /// ⌘, in the open bar, or a click on "⌘, Settings" in the key strip: the settings window.
    var onSettings: ((Candidate?) -> Void)?

    init(model: AppModel) {
        self.model = model
        super.init()
        // Battery levels and the speed test arrive later: the lines follow while the bar is open.
        let later = model.$batteries.map { _ in () }.merge(with: model.$speedRunning.map { _ in () }).merge(with: model.$network.map { _ in () }).merge(with: model.$btDevices.map { _ in () })
            .merge(with: model.files.$result.map { _ in () }).merge(with: model.$collection.map { _ in () }).merge(with: model.translator.$outcome.map { _ in () })
            .merge(with: NotificationCenter.default.publisher(for: .shotTextRead).map { _ in () })   // 0.22
        looker.onEnd = { [weak self] in
            guard let self, self.isOpen else { return }
            self.panel?.makeKeyAndOrderFront(nil)
            self.state.opened += 1
        }
        watching.append(later.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] in
            guard let self, self.isOpen else { return }
            let keep = self.state.selected
            self.refresh()
            self.state.selected = min(keep, max(0, self.state.lines.count - 1))
        })
    }

    var isOpen: Bool { panel?.isVisible == true }
    var windowNumber: Int? { isOpen ? panel?.windowNumber : nil }
    private var width: CGFloat { model.look == .preview ? 780 : 640 }

    func toggle() { isOpen ? close() : open() }

    func open(typed text: String = "", snippetsOnly: Bool = false) {
        model.refreshApps()
        model.readBatteries()
        model.refreshShortcuts()
        state.snippetsOnly = snippetsOnly
        state.lastFilesOf = nil
        arrowUsed = false
        state.recallHint = snippetsOnly || !text.isEmpty ? nil : LastText.hint(LastBarText.value)
        if panel == nil {
            let p = FloatingPanel.make()
            p.delegate = self
            let view = BarView(state: state, model: model,
                               onType: { [weak self] in self?.typed($0) },
                               onMove: { [weak self] in self?.move($0) },
                               onRun: { [weak self] index, alt in self?.run(index, alt: alt) },
                               onClose: { [weak self] in self?.escape() },
                               onSettings: { [weak self] in self?.settings() },
                               onHeight: { [weak self] in self?.resize($0) })
            p.contentView = NSHostingView(rootView: view)
            panel = p
        }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        top = area.maxY - area.height * 0.2
        centre = area.midX
        state.note = nil
        typed(text)
        state.opened += 1
        panel?.place(width: width, height: height, top: top, centre: centre)
        panel?.makeKeyAndOrderFront(nil)
        if keys == nil {
            keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, self.isOpen, event.window === self.panel else { return event }
                let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
                let key = Int(event.keyCode)
                if mods.isEmpty {
                    if key == kVK_Tab, self.tab() { return nil }
                    if key == kVK_Delete, self.state.typed.isEmpty, self.state.lastFilesOf != nil { self.showLastFiles(of: nil); return nil }
                    return event
                }
                if mods == .control {
                    if key == kVK_Delete, self.hideChosen() { return nil }
                    if key == kVK_Return, let path = self.chosenFile { self.sendToPhone(path); return nil }
                    return event
                }
                if mods == .option {
                    if key == kVK_Return, let path = self.chosenFile { self.copyPath(path); return nil }
                    if key == kVK_UpArrow, let path = self.chosenFile { self.collect(path); return nil }
                    // 0.42: ⌥A…⌥Z run lines 10–35, as ⌘1…⌘9 run lines 1–9 (read by key code: ⌥A types "å").
                    if let press = ListKey.press(keyCode: event.keyCode, command: false, option: true, control: false, shift: false),
                       let i = ListKey.index(of: press), i < self.state.lines.count { self.run(i, alt: false); return nil }
                    return event
                }
                guard mods == .command else { return event }
                if key == kVK_Return { self.run(self.state.selected, alt: true); return nil }
                if key == kVK_ANSI_Comma { self.settings(); return nil }
                if key == kVK_ANSI_Y, let path = self.chosenFile { self.look(at: path); return nil }
                if let n = Int(event.charactersIgnoringModifiers ?? ""), n >= 1, n <= 9, n <= self.state.lines.count { self.run(n - 1, alt: false); return nil }
                return event
            }
        }
    }

    /// Puts new words in the field (a search's short word and a space).
    func retype(_ text: String) {
        typed(text)
        state.opened += 1
    }

    /// ⌘, — the bar goes, the settings window comes.
    private func settings() {
        frontBefore = nil   // Settings takes the keyboard, not the app from before a look.
        let line = chosen   // 0.20: Settings opens on the page that fits this line.
        close()
        onSettings?(line)
    }

    /// Esc: what is in the field is what ↑ brings back next time.
    private func escape() { pendingText = state.typed; close() }

    /// ⌃⌫ on an app or Mac line: gone from the bar for good (Settings › Removed brings it back).
    private func hideChosen() -> Bool {
        guard !state.snippetsOnly, let line = chosen, HiddenLines.canHide(line), HiddenState.shared.hide(line) else { return false }
        let keep = state.selected
        let message = "Hidden — bring it back in Settings › Removed"
        refresh()
        state.selected = min(keep, max(0, state.lines.count - 1))
        state.note = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            if self?.state.note == message { self?.state.note = nil }
        }
        return true
    }

    func close() {
        guard isOpen else { return }
        if let text = pendingText, !state.snippetsOnly, state.lastFilesOf == nil,
           !text.trimmingCharacters(in: .whitespaces).isEmpty { LastBarText.value = text }
        pendingText = nil
        looker.end()
        panel?.orderOut(nil)
        state.typed = ""
        state.lines = []
        state.lastFilesOf = nil
        model.files.stop()
        // After a look this app was in front: the app the user came from gets the keyboard back.
        if let app = frontBefore { frontBefore = nil; app.activate() }
    }

    func windowDidResignKey(_ notification: Notification) { if !staysOpen && !looker.isLooking { close() } }

    // MARK: Files

    private var chosen: Candidate? { state.lines.indices.contains(state.selected) ? state.lines[state.selected] : nil }
    /// The file or folder of the chosen line.
    private var chosenFile: String? { chosen.flatMap(model.filePath(for:)) }

    /// ⇥ on a folder goes inside; on an app it shows the app's last files. False = ⇥ moves down as usual.
    private func tab() -> Bool {
        guard let line = chosen else { return false }
        if let path = model.filePath(for: line), model.isFolder(line) {
            state.lastFilesOf = nil
            retype(FilePlace.short(path, home: AppModel.isDemo ? "/Users/alex" : NSHomeDirectory()) + "/")
            return true
        }
        if line.kind == .app, let app = model.app(for: line) { showLastFiles(of: app); return true }
        return false
    }

    func showLastFiles(of app: AppEntry?) {
        state.lastFilesOf = app
        retype("")
    }

    private func copyPath(_ path: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
        flash("Path copied")
    }

    /// ⌃↩ on a file line: AMS Hand Over sends it to the iPhone (a folder or a missing Hand Over only beeps).
    private func sendToPhone(_ path: String) {
        guard HandOverApp.isInstalled, !HandOverApp.isFolder(path), FileManager.default.fileExists(atPath: path) else { NSSound.beep(); return }
        HandOverApp.send([path])
        flash(SendToPhone.done)
    }

    private func collect(_ path: String) {
        let isIn = model.collection.toggle(path)
        state.note = isIn ? "Collected" : "Taken out"
    }

    private func look(at path: String) {
        guard FileManager.default.fileExists(atPath: path) else { state.note = "Not on this Mac"; return }
        if frontBefore == nil, !NSApp.isActive { frontBefore = NSWorkspace.shared.frontmostApplication }
        looker.look(at: path)
    }

    /// For checks: what a key does, without the key.
    func press(_ name: String) {
        switch name {
        case "tab": _ = tab()
        case "look": if let path = chosenFile { look(at: path) }
        case "collect": if let path = chosenFile { collect(path) }
        case "back": showLastFiles(of: nil)
        case "down": move(1)
        case "settings": if isOpen { settings() }
        default: break
        }
    }

    /// The same question again (an answer arrived, the collection changed).
    private func refresh() {
        let note = state.note
        typed(state.typed)
        state.note = note
    }

    /// The look changed in Settings while the bar is open.
    func lookChanged() {
        if isOpen {
            typed(state.typed)
            panel?.place(width: width, height: height, top: top, centre: centre)
        }
    }

    private func typed(_ text: String) {
        pendingText = nil
        state.typed = text
        if state.snippetsOnly { model.files.search(nil) }
        else if let app = state.lastFilesOf { model.files.search(.init(typed: text, app: app.path)) }
        else { model.files.search(FileQuery.parse(text) == nil ? nil : .init(typed: text, app: nil)) }
        state.lines = ordered(model.results(for: text, snippetsOnly: state.snippetsOnly, lastFilesOf: state.lastFilesOf))
        state.selected = 0
        state.noteTone = .good
        state.note = nil
    }

    /// With coloured groups the lines stand group by group, so ↓ and ⌘1–9 follow what is seen.
    private func ordered(_ lines: [Candidate]) -> [Candidate] {
        model.look == .groups && !state.snippetsOnly ? Ranking.grouped(lines).flatMap(\.lines) : lines
    }

    private func move(_ by: Int) {
        // ↑ in the empty bar, before any arrow key: what was typed last time comes back (0.19).
        if by < 0, !state.snippetsOnly, state.lastFilesOf == nil,
           LastText.recalls(typed: state.typed, arrowUsed: arrowUsed, last: LastBarText.value) {
            arrowUsed = true
            state.recallHint = nil
            retype(LastBarText.value)
            return
        }
        arrowUsed = true
        state.recallHint = nil
        guard !state.lines.isEmpty else { return }
        state.selected = (state.selected + by + state.lines.count) % state.lines.count
    }

    private func run(_ index: Int, alt: Bool) {
        guard state.lines.indices.contains(index) else { return }
        pendingText = state.typed
        onRun?(state.lines[index], alt)
    }

    private func resize(_ newHeight: CGFloat) {
        guard newHeight > 10, abs(newHeight - height) > 0.5 || panel?.frame.width != width else { return }
        height = newHeight
        if isOpen { panel?.place(width: width, height: height, top: top, centre: centre) }
    }

    /// Shows a short word ("Copied") and closes the bar a moment later.
    func flash(_ note: String, tone: BarNoteTone = .good) {
        state.noteTone = tone
        state.note = note
        DispatchQueue.main.asyncAfter(deadline: .now() + (tone == .warn ? 2.0 : 0.7)) { [weak self] in self?.close() }
    }
}

// MARK: The text field

/// A plain text field that hands ↑ ↓ ↩ Esc to the bar.
struct BarField: NSViewRepresentable {
    @Binding var text: String
    var opened: Int
    var placeholder = "Type a name, a sum, a web address or a snippet"
    var onMove: (Int) -> Void
    var onReturn: () -> Void
    var onEscape: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: NSFont.preferredFont(forTextStyle: .title2).pointSize)
        field.placeholderString = placeholder
        field.delegate = context.coordinator
        field.setAccessibilityIdentifier("barField")
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.placeholderString != placeholder { field.placeholderString = placeholder }
        if field.stringValue != text { field.stringValue = text }
        if context.coordinator.opened != opened {
            context.coordinator.opened = opened
            DispatchQueue.main.async {
                field.window?.makeFirstResponder(field)
                field.currentEditor()?.selectedRange = NSRange(location: field.stringValue.count, length: 0)
            }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: BarField
        var opened = -1
        init(_ parent: BarField) { self.parent = parent }

        func controlTextDidChange(_ note: Notification) {
            if let field = note.object as? NSTextField { parent.text = field.stringValue }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.moveUp(_:)): parent.onMove(-1)
            case #selector(NSResponder.moveDown(_:)), #selector(NSResponder.insertTab(_:)): parent.onMove(1)
            case #selector(NSResponder.insertBacktab(_:)): parent.onMove(-1)
            case #selector(NSResponder.insertNewline(_:)): parent.onReturn()
            case #selector(NSResponder.cancelOperation(_:)): parent.onEscape()
            default: return false
            }
            return true
        }
    }
}

// MARK: The bar

private struct HeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct BarView: View {
    @ObservedObject var state: BarState
    @ObservedObject var model: AppModel
    var onType: (String) -> Void
    var onMove: (Int) -> Void
    var onRun: (Int, Bool) -> Void
    var onClose: () -> Void
    var onSettings: () -> Void
    var onHeight: (CGFloat) -> Void

    private var look: BarLook { model.look }
    private var chosen: Candidate? { state.lines.indices.contains(state.selected) ? state.lines[state.selected] : nil }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.title2).foregroundStyle(.secondary)
                if state.snippetsOnly {
                    Image(systemName: "text.cursor").font(.title2).foregroundStyle(Palette.snippets)
                        .help("Snippets only")
                }
                if let app = state.lastFilesOf {
                    Label("\(app.name) › last files", systemImage: "clock.arrow.circlepath")
                        .font(.callout).lineLimit(1).fixedSize()
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .foregroundStyle(Palette.files)
                        .background(Palette.files.opacity(0.15), in: Capsule())
                        .accessibilityIdentifier("lastFilesOf")
                }
                BarField(text: Binding(get: { state.typed }, set: { onType($0) }), opened: state.opened,
                         placeholder: state.snippetsOnly ? "Snippets only — type a name or keyword"
                            : state.lastFilesOf != nil ? "Type to narrow — ⌫ goes back"
                            : "Type a name, a sum or a web address — a space first finds files",
                         onMove: onMove, onReturn: { onRun(state.selected, false) }, onEscape: onClose)
                if let note = state.note {
                    Label(note, systemImage: state.noteTone.symbol).font(.callout).foregroundStyle(state.noteTone.colour).lineLimit(1)
                } else if state.snippetsOnly {
                    Text("Snippets only").font(.callout).foregroundStyle(Palette.snippets)
                } else if let hint = state.recallHint, state.typed.isEmpty {
                    Text(hint).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        .help("↑ brings back what you typed last time")
                        .accessibilityIdentifier("recallHint")
                } else {
                    Text("⌘ ⌘").font(.callout).foregroundStyle(.tertiary).help("Two taps on ⌘ open and close the bar")
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)

            if model.alfredDoubles {
                Label("Alfred is expanding snippets too — words vanish. Settings › Snippets says how to fix it.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.bottom, 6)
            }

            if model.listenerWarning {
                Label("A key listener keeps stopping (more than 3 times today). Settings › Self-check.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.bottom, 6)
                    .accessibilityIdentifier("listenerWarning")
            }

            if !model.collection.isEmpty {
                Label(model.collection.summary, systemImage: "tray.full")
                    .font(.caption).foregroundStyle(Palette.files).lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.bottom, 6)
                    .accessibilityIdentifier("collected")
            }

            if !state.lines.isEmpty {
                Divider()
                switch state.snippetsOnly && look == .groups ? .slim : look {
                case .slim: scrolling { list(tinted: state.snippetsOnly, kindWords: !state.snippetsOnly) }
                case .groups: scrolling { groups }
                case .preview:
                    HStack(alignment: .top, spacing: 0) {
                        scrolling { list(tinted: true, kindWords: false) }.frame(maxWidth: .infinity)
                        Divider()
                        PreviewPane(line: chosen, model: model).frame(width: 300)
                    }
                }
                // What the keys do with the chosen line — always in sight.
                Divider()
                HStack(spacing: 10) {
                    Text(chosen.map { Self.keyLine(for: $0, folder: model.isFolder($0)) } ?? "").font(.caption).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("keyLine")
                    // Settings from the bar: the key, and the same by a click.
                    Button(action: onSettings) {
                        Label("⌘, Settings", systemImage: "gearshape").font(.caption).lineLimit(1).fixedSize()
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .help("Opens Settings")
                    .accessibilityIdentifier("barSettings")
                }
                .padding(.horizontal, 14).padding(.vertical, 5)
            }
        }
        .frame(width: look == .preview ? 780 : 640)
        .fixedSize(horizontal: false, vertical: true)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.separator, lineWidth: 1))
        .background(GeometryReader { Color.clear.preference(key: HeightKey.self, value: $0.size.height) })
        .onPreferenceChange(HeightKey.self) { onHeight($0) }
        .onChange(of: model.look) { _, _ in onHeight(0) }
    }

    /// The lines scroll after about nine; ↑ ↓ keep the chosen line in sight.
    private func scrolling<Content: View>(@ViewBuilder _ make: () -> Content) -> some View {
        let content = make()
        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) { content }
                .frame(maxHeight: 340)
                .fixedSize(horizontal: false, vertical: true)
                .onChange(of: state.selected) { _, new in
                    withAnimation(.easeOut(duration: 0.1)) { proxy.scrollTo("barRow-\(new)") }
                }
        }
    }

    private func list(tinted: Bool, kindWords: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(state.lines.enumerated()), id: \.element.id) { index, line in
                row(line, index: index, tinted: tinted, kindWord: kindWords)
            }
        }
        .padding(.vertical, 4)
    }

    private var groups: some View {
        let grouped = Ranking.grouped(state.lines)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(grouped, id: \.kind) { group in
                Text(group.kind.heading).font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.colour(for: group.kind))
                    .padding(.horizontal, 14).padding(.top, 5).padding(.bottom, 1)
                ForEach(group.lines) { line in
                    row(line, index: state.lines.firstIndex(of: line) ?? 0, tinted: true, kindWord: false)
                }
            }
        }
        .padding(.bottom, 4)
    }

    private func row(_ line: Candidate, index: Int, tinted: Bool, kindWord: Bool) -> some View {
        let isChosen = index == state.selected
        return HStack(spacing: 8) {
            LineIcon(line: line, model: model, tinted: tinted).frame(width: 20, height: 20)
            Text(line.title).lineLimit(1).layoutPriority(2)
                .foregroundStyle(line.id == "translate:missing" || line.id == "translate:failed" ? Palette.colour(named: "amber") : Color.primary)
            if !line.keyword.isEmpty { KeyWord(text: line.keyword) }
            if let path = model.filePath(for: line), model.collection.paths.contains(path) {
                Image(systemName: "tray.full").font(.caption).foregroundStyle(Palette.files).help("In the collection")
            }
            Text(line.detail).font(.callout).foregroundStyle((HandOverStatus.isWarning(line.detail) || Commands2.isWarning(line)) ? AnyShapeStyle(Palette.colour(named: "amber")) : AnyShapeStyle(.secondary)).lineLimit(1).truncationMode(.middle).layoutPriority(0)
            Spacer(minLength: 6)
            // The chosen line says what Return does; the others show their own key.
            Text(isChosen ? (Self.verb(for: line).isEmpty ? "" : "↩ " + Self.verb(for: line)) : (kindWord ? line.kind.word + " · " : "") + (ListKey.label(forIndex: index) ?? ""))   // 0.42: ⌥A…⌥Z from line 10
                .font(.caption).foregroundStyle(isChosen ? .primary : .secondary).lineLimit(1).layoutPriority(1)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(isChosen ? Color.accentColor.opacity(0.22) : .clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onTapGesture { onRun(index, false) }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("barRow-\(index)")
        .id("barRow-\(index)")
    }

    /// What Return does with a line.
    static func verb(for line: Candidate) -> String {
        if let v = Commands2.verb(for: line) { return v }
        if line.id.hasPrefix("searchhint:") { return "Start" }
        if line.id.hasPrefix("search:") { return "Search" }
        if line.id.hasPrefix("timer:start:") { return "Start" }
        if line.id.hasPrefix("timer:stop:") { return "Stop" }
        if line.id == "translate:missing" { return "Open" }
        if line.id == "translate:wait" || line.id == "translate:failed" { return line.id == "translate:wait" ? "Wait" : "" }
        if line.id == "battery:reading" || line.id == "speed:running" || line.id == "net:reading" || line.id == "file:searching" { return "Wait" }
        if line.id == "file:hint" || line.id == "file:none" || line.id == "timer:hint" { return "" }
        if line.id.hasPrefix("collect:") { return "Do it" }
        // 0.22: the word says what ↩ really does on the screenshot lines.
        if line.id == "shot:reading" { return "Wait" }
        if line.id == "shot:none" { return "" }
        if line.id.hasPrefix("file:/"), ShotAsk.isShot(String(line.id.dropFirst(5))) { return "Copy" }
        switch line.kind {
        case .app, .link, .file: return "Open"
        case .snippet: return "Type it"
        case .command: return "Run"
        case .answer: return "Copy"
        }
    }

    /// The keys for a line, for the strip under the preview.
    static func keyLine(for line: Candidate, folder: Bool = false) -> String {
        let base = baseKeyLine(for: line, folder: folder)
        // ⌃⌫ hides an app or Mac line for good (0.19).
        guard HiddenLines.canHide(line) else { return base }
        return base.replacingOccurrences(of: "  ·  Esc Close", with: "  ·  ⌃⌫ Hide  ·  Esc Close")
    }

    private static func baseKeyLine(for line: Candidate, folder: Bool) -> String {
        if let k = Commands2.keyLine(for: line) { return k }
        switch line.kind {
        case .file where line.id.hasPrefix("collect:"): return "↩ Do it with all collected files  ·  ↑ ↓ Move  ·  Esc Close"
        case .file where line.id.hasPrefix("file:/") && ShotAsk.isShot(String(line.id.dropFirst(5))):
            return "↩ Copy the picture  ·  ⌘↩ Change its marks in Hand Over  ·  ⌘Y Look at it  ·  ⌥↩ Copy path  ·  ⌃↩ To iPhone  ·  Esc Close"
        case .file where !line.id.hasPrefix("file:/"): return "Space first: a file's name  ·  in + words: inside files  ·  ~ or /: walk through folders"
        case .file: return "↩ Open  ·  ⌘↩ Show in Finder  ·  ⌥↩ Copy path  ·  ⌘Y Look at it  ·  ⌥↑ Collect" + (folder ? "  ·  ⇥ Go inside" : (HandOverApp.isInstalled ? "  ·  ⌃↩ To iPhone" : ""))
        case .app: return "↩ Open  ·  ⌘↩ Show in Finder  ·  ⇥ Its last files  ·  ↑ ↓ Move  ·  Esc Close"
        case .link where line.id.hasPrefix("searchhint:"): return "↩ Start the search  ·  ↑ ↓ Move  ·  Esc Close"
        case .link: return "↩ Open  ·  ⌘↩ Copy the address  ·  ↑ ↓ Move  ·  Esc Close"
        case .snippet: return "↩ Type it where the cursor was  ·  ⌘↩ Copy the text  ·  Esc Close"
        case .command where line.id.hasPrefix("shortcut:"): return "↩ Run  ·  ⌘↩ Change it in Shortcuts  ·  ↑ ↓ Move  ·  Esc Close"
        case .command: return "↩ Run  ·  ↑ ↓ Move  ·  Esc Close"
        case .answer where line.id == "translate:missing": return "↩ Open System Settings (Language & Region)  ·  Esc Close"
        case .answer where line.id.hasPrefix("translate:done") || line.id == "translate:same": return "↩ Copy the translation  ·  Esc Close"
        case .answer where line.id.hasPrefix("timer:start:"): return "↩ Start the timer  ·  Esc Close"
        case .answer where line.id.hasPrefix("timer:stop:"): return "↩ Stop the timer  ·  Esc Close"
        case .answer where line.id == "timer:hint": return "Type timer and a number: minutes (timer 3), or 30s, 2h  ·  Esc Close"
        case .answer where line.id == "shot:reading": return "The screenshots are being read; the list fills in by itself  ·  Esc Close"
        case .answer where line.id == "shot:none": return "Type hist and a word that stands in the screenshot  ·  Esc Close"
        case .answer: return "↩ Copy the answer  ·  Esc Close"
        }
    }
}

/// "What you type": a short name or a snippet keyword, in a small capsule.
struct KeyWord: View {
    let text: String
    var body: some View {
        Text(text).font(.caption.monospaced()).lineLimit(1)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(.quaternary, in: Capsule())
            .help("Typing this finds it at once")
    }
}

/// An app's own icon, or Apple's symbol for the kind of line.
struct LineIcon: View {
    let line: Candidate
    let model: AppModel
    var tinted = true

    var body: some View {
        if line.kind == .link, let own = model.link(for: line)?.symbol, TimerPlan.isSymbolName(own) {
            // 0.46: a link with an icon of its own
            Image(systemName: own).resizable().scaledToFit().padding(2)
                .foregroundStyle(tinted ? AnyShapeStyle(Palette.colour(for: line.kind)) : AnyShapeStyle(.secondary))
        } else if line.kind == .app, let app = model.app(for: line) {
            Image(nsImage: Icons.icon(forFile: app.path)).resizable().interpolation(.high)
        } else if let image = Commands2.appIcon(for: line) {
            Image(nsImage: image).resizable().interpolation(.high)
        } else if let path = model.filePath(for: line), ShotAsk.isShot(path), let thumb = Icons.thumbnail(path) {
            // 0.21: a history line shows a small picture of the screenshot.
            Image(nsImage: thumb).resizable().interpolation(.high).scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 3))
        } else if let path = model.filePath(for: line) {
            Image(nsImage: Icons.fileIcon(path, isFolder: model.isFolder(line))).resizable().interpolation(.high)
        } else {
            Image(systemName: symbol).resizable().scaledToFit().padding(2)
                .foregroundStyle(tinted ? AnyShapeStyle(Palette.colour(for: line.kind)) : AnyShapeStyle(.secondary))
        }
    }

    private var symbol: String {
        if let s = Commands2.symbol(for: line) { return s }
        switch line.kind {
        case .link where line.id.hasPrefix("search"): return "magnifyingglass"
        case .link:
            switch model.link(for: line)?.kind {
            case .folderOrFile: return "folder"
            case .appPage: return "app.badge"
            default: return "globe"
            }
        case .command where line.id.hasPrefix("desk:"): return line.id == "desk:new" ? "plus.rectangle.on.rectangle" : "menubar.dock.rectangle"
        case .command where line.id.hasPrefix("plan:"):   // 0.38; 0.42 the plan's own icon
            if line.id == "plan:new" { return "plus" }
            return model.library.activePlans.first { "plan:\($0.id)" == line.id }?.icon ?? TimerPlan.plainSymbol
        case .answer where line.id == "plan:skip": return "forward.end"
        case .answer where line.id == "plan:stop": return "stop"
        case .command:
            if let action = model.action(for: line) { return action.symbol }
            if Shortcuts.name(of: line) != nil { return OwnKey.Kind.shortcut.symbol }
            return Command(rawValue: String(line.id.dropFirst("command:".count)))?.symbol ?? line.kind.symbol
        case .answer where line.id.hasPrefix("bright:"): return "sun.max"
        case .answer where line.id.hasPrefix("battery:"): return "battery.75percent"
        case .answer where line.id.hasPrefix("speed:"): return "speedometer"
        case .answer where line.id.hasPrefix("net:Wi-Fi"): return "wifi"
        case .answer where line.id.hasPrefix("net:Ping"): return "waveform.path.ecg"
        case .answer where line.id.hasPrefix("net:"): return "network"
        case .answer where line.id == "translate:missing" || line.id == "translate:failed": return "exclamationmark.triangle"
        case .answer where line.id.hasPrefix("translate:"): return "character.bubble"
        case .answer where line.id.hasPrefix("timer:"): return "timer"
        case .file where line.id.hasPrefix("collect:"):
            return FileCollection.Action(rawValue: String(line.id.dropFirst("collect:".count)))?.symbol ?? (line.id == SendToPhone.allID ? SendToPhone.symbol : "tray.full")
        case .file where line.id == "file:searching": return "hourglass"
        case .file: return "doc.text.magnifyingglass"
        default: return line.kind.symbol
        }
    }
}

enum Icons {
    private static let cache = NSCache<NSString, NSImage>()
    private static let thumbs = NSCache<NSString, NSImage>()

    /// 0.21: a small copy of a picture for a history line (made once, by its path and date).
    static func thumbnail(_ path: String, size: Int = 96) -> NSImage? {
        // Hand Over rewrites the same file when marks change, so its date is part of the key (one quick look at the file).
        let date = (try? FileManager.default.attributesOfItem(atPath: path)[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let key = "\(path)|\(date)|\(size)" as NSString
        if let hit = thumbs.object(forKey: key) { return hit }
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                    kCGImageSourceThumbnailMaxPixelSize: size] as CFDictionary) else { return nil }
        let image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        thumbs.setObject(image, forKey: key)
        return image
    }
    static func icon(forFile path: String) -> NSImage {
        if let hit = cache.object(forKey: path as NSString) { return hit }
        let image = NSWorkspace.shared.icon(forFile: path)
        cache.setObject(image, forKey: path as NSString)
        return image
    }
}

/// The right-hand panel of the third look: more about the line the user is on.
struct PreviewPane: View {
    let line: Candidate?
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let line {
                HStack(spacing: 8) {
                    LineIcon(line: line, model: model).frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(line.title).font(.headline).lineLimit(2)
                        Text(line.kind.word).font(.caption).foregroundStyle(Palette.colour(for: line.kind))
                    }
                }
                switch line.kind {
                case .app:
                    if let app = model.app(for: line) { grey(app.path) }
                case .link:
                    grey(line.detail)
                case .snippet:
                    if let s = model.snippet(for: line) {
                        Text(s.text).font(.callout).lineLimit(9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(6).background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
                    }
                case .command, .answer:
                    grey(line.detail)
                case .file:
                    if let path = model.filePath(for: line), ShotAsk.isShot(path), let big = Icons.thumbnail(path, size: 480) {
                        Image(nsImage: big).resizable().interpolation(.high).scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        grey(line.detail)
                    } else {
                        grey(model.filePath(for: line) ?? line.detail)
                    }
                }
                if !line.keyword.isEmpty {
                    HStack(spacing: 4) { Text("You type").font(.caption).foregroundStyle(.secondary); KeyWord(text: line.keyword) }
                }
                if let use = model.uses.byKey[line.id] {
                    grey("Picked \(use.count) \(use.count == 1 ? "time" : "times")")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(10)
    }

    private func grey(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary).lineLimit(3).truncationMode(.middle)
    }
}

// MARK: Fill-in snippets

/// Asks for the words of a fill-in snippet ("{ask:Name}") in a small window, then hands them back.
@MainActor
final class FillInController: NSObject, NSWindowDelegate {
    private var panel: FloatingPanel?
    private var done: (([String: String]?) -> Void)?

    func ask(title: String, fields: [String], done: @escaping ([String: String]?) -> Void) {
        finish(nil)
        self.done = done
        let p = FloatingPanel.make()
        p.delegate = self
        let host = NSHostingView(rootView: FillInView(title: title, fields: fields) { [weak self] in self?.finish($0) })
        p.contentView = host
        let size = host.fittingSize
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        p.place(width: size.width, height: size.height, top: area.maxY - area.height * 0.2, centre: area.midX)
        panel = p
        p.makeKeyAndOrderFront(nil)
    }

    var windowNumber: Int? { panel?.isVisible == true ? panel?.windowNumber : nil }

    func windowDidResignKey(_ notification: Notification) { finish(nil) }

    private func finish(_ answers: [String: String]?) {
        guard let done else { return }
        self.done = nil
        panel?.orderOut(nil)
        panel = nil
        done(answers)
    }
}

struct FillInView: View {
    let title: String
    let fields: [String]
    var done: ([String: String]?) -> Void
    @State private var answers: [String: String] = [:]
    @FocusState private var focus: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: "text.cursor").font(.headline).foregroundStyle(Palette.snippets)
            ForEach(fields, id: \.self) { field in
                HStack {
                    Text(field).frame(width: 110, alignment: .leading)
                    TextField(field, text: Binding(get: { answers[field] ?? "" }, set: { answers[field] = $0 }))
                        .textFieldStyle(.roundedBorder)
                        .focused($focus, equals: field)
                        .accessibilityIdentifier("fillIn-\(field)")
                }
            }
            HStack {
                Spacer()
                Button { done(nil) } label: { Label("Cancel", systemImage: "xmark").frame(width: 90) }
                    .keyboardShortcut(.cancelAction)
                Button { done(answers) } label: { Label("Type it", systemImage: "keyboard").frame(width: 90) }
                    .buttonStyle(.borderedProminent).tint(Palette.snippets)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("fillInType")
            }
        }
        .padding(14)
        .frame(width: 420)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.separator, lineWidth: 1))
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { focus = fields.first } }
    }
}
