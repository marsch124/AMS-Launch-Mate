import SwiftUI
import AppKit
import LaunchCore

// The settings window: a sidebar of pages, the page on the right.

// SwiftUI has a `Link` too; in this file `Link` means the user's link.

enum SettingsPage: String, CaseIterable, Identifiable {
    case snippets, links, searches, shortNames, keys, desks, plans, bar, cloud, alfred, permissions, selfCheck = "selfcheck", removed, guide, news
    var id: String { rawValue }
    var title: String {
        switch self {
        case .snippets: return "Snippets"
        case .links: return "Links"
        case .searches: return "Web searches"
        case .shortNames: return "Short names"
        case .keys: return "Keys"
        case .desks: return "Desk setups"
        case .plans: return "Focus timer"
        case .bar: return "The bar"
        case .cloud: return "iCloud"
        case .alfred: return "Bring over from Alfred"
        case .permissions: return "Permissions"
        case .selfCheck: return "Self-check"
        case .removed: return "Removed"
        case .guide: return "How it works"
        case .news: return "What's new"
        }
    }
    var symbol: String {
        switch self {
        case .snippets: return "text.cursor"
        case .links: return "link"
        case .searches: return "magnifyingglass.circle"
        case .shortNames: return "abc"
        case .keys: return "keyboard"
        case .desks: return "menubar.dock.rectangle"
        case .plans: return TimerPlan.plainSymbol   // 0.49.1: the target (was the numbered list)
        case .bar: return "magnifyingglass"
        case .cloud: return "icloud"
        case .alfred: return "square.and.arrow.down"
        case .permissions: return "lock.shield"
        case .selfCheck: return "stethoscope"
        case .removed: return "archivebox"
        case .guide: return "questionmark.circle"
        case .news: return "sparkles"
        }
    }
    /// 0.42: pages with a list: ⌘1…⌘9 and ⌥A…⌥Z take its rows (no text box in focus). Elsewhere ⌘1…⌘9 open pages.
    var hasList: Bool {
        switch self {
        case .snippets, .links, .searches, .shortNames, .keys, .desks, .plans, .permissions, .removed: return true
        default: return false
        }
    }
    var colour: Color {
        switch self {
        case .snippets: return Palette.snippets
        case .links: return Palette.links
        case .searches: return Palette.searches
        case .shortNames: return Palette.shortNames
        case .keys: return Palette.keys
        case .desks: return Palette.desks
        case .plans: return Palette.plans
        case .bar: return Palette.bar
        case .cloud: return Palette.cloud
        case .alfred: return Palette.alfred
        case .permissions: return Palette.permissions
        case .selfCheck: return Palette.selfCheck
        case .removed: return Palette.removed
        case .guide: return Palette.guide
        case .news: return Palette.news
        }
    }
}

/// 0.37: true while the snippet search has words in it. Then ⌘1…⌘9 take result lines, not pages.
final class SnippetSearchState: ObservableObject {
    static let shared = SnippetSearchState()
    @Published var searching = false
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var snippetSearch = SnippetSearchState.shared
    @State private var page: SettingsPage = .snippets
    @Environment(\.colorScheme) private var scheme
    /// 0.31: true while ⌘ is held — the first nine pages show their ⌘1…⌘9.
    @State private var commandHeld = false
    /// 0.42: true while ⌃ is held — the first nine pages show their ⌃1…⌃9.
    @State private var controlHeld = false
    @State private var flagsMonitor: Any?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(SettingsPage.allCases, selection: Binding<SettingsPage?>(get: { page }, set: { if let p = $0 { page = p } })) { p in
                    Label {
                        HStack(spacing: 4) {
                            Text(p.title)
                            Spacer(minLength: 0)
                            // 0.42: ⌃n always; ⌘n only on a page without a list (there ⌘n takes a row).
                            if controlHeld || (commandHeld && !page.hasList),
                               let n = SettingsPage.allCases.firstIndex(of: p), n < 9 {
                                Text("\(controlHeld ? "⌃" : "⌘")\(n + 1)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                    .accessibilityIdentifier("pageKey-\(n + 1)")
                            }
                        }
                    } icon: { Image(systemName: p.symbol).foregroundStyle(p.colour) }
                        .tag(p)
                        .accessibilityIdentifier("page-\(p.rawValue)")
                }
                .listStyle(.sidebar)
                // 0.19.1: the key that closes this window stands under the version (both on one line
                // need about 235 pt; the list is 200 pt wide).
                VStack(spacing: 1) {
                    Text("Version \(Guide.version) (\(Guide.build))")
                        .accessibilityIdentifier("versionLine")
                    // 0.23: the keys of this window stand here, short (they were a line above every page).
                    // 0.42: ⌘1–9 and ⌥A–Z take the lines of a list, ⌃1–9 the pages.
                    Text("Esc close  ·  ⌘F search  ·  N new\n⌘1–9 ⌥A–Z line  ·  ⌃1–9 page")
                        .accessibilityIdentifier("keysLine")
                }
                .font(.caption).foregroundStyle(.secondary)
                .padding(.vertical, 6)
            }
            .frame(width: 200)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                if let problem = model.saveProblem {
                    Text(problem).font(.callout).foregroundStyle(.red).padding(.horizontal, 12).padding(.top, 8)
                }
                if let notice = model.notice {
                    Text(notice).font(.callout).foregroundStyle(Palette.colour(named: "amber")).padding(.horizontal, 12).padding(.top, 8)
                }
                pageView
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            // 0.23: at night the right panel is a lighter grey, so it does not melt into a dark app behind the window
            // (it was the same black). By day it stays white.
            .background(scheme == .dark ? Color(white: 0.17) : Color.clear)
            .accessibilityIdentifier("settingsPanel")
        }
        .frame(minWidth: 820, idealWidth: 860, minHeight: 540, idealHeight: 580)
        // 0.31: ⌘1…⌘9 open the first nine pages (hidden buttons carry the keys).
        .background {
            ForEach(Array(SettingsPage.allCases.prefix(9).enumerated()), id: \.offset) { i, p in
                Button("") { numberKey(i + 1) }
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                    .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
            }
        }
        .onAppear {
            flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
                let held = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                commandHeld = held == .command
                controlHeld = held == .control
                return event
            }
        }
        .onDisappear {
            if let flagsMonitor { NSEvent.removeMonitor(flagsMonitor) }
            flagsMonitor = nil; commandHeld = false; controlHeld = false
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("numberKey"))) { note in
            if let n = note.object as? Int { numberKey(n) }   // check link amslaunch://numberkey/<n>
        }
        // 0.42: ⌃1…⌃9, and ⌘1…⌘9 / ⌥A…⌥Z with no text box in focus (sent by AppDelegate's key watcher).
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("listKey"))) { note in
            guard let press = note.object as? ListKey.Press else { return }
            switch ListKey.settingsAction(press, textFocused: false, pageHasList: page.hasList) {
            case .page(let i): if i < SettingsPage.allCases.count { page = SettingsPage.allCases[i] }
            case .row(let i): NotificationCenter.default.post(name: Notification.Name("rowKey"), object: i)
            case .asBefore, .nothing: break
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("showPage"))) { note in
            if let raw = note.object as? String, let p = SettingsPage(rawValue: raw) { page = p }
        }
    }

    /// ⌘1…⌘9. 0.37: while the snippet search shows results, the number takes that result line.
    private func numberKey(_ n: Int) {
        switch NumberKey.target(number: n, searching: page == .snippets && snippetSearch.searching, resultCount: 9) {
        case .result: NotificationCenter.default.post(name: Notification.Name("pickResult"), object: n)
        case .page(let i): if i < SettingsPage.allCases.count { page = SettingsPage.allCases[i] }
        case .nothing: break
        }
    }

    @ViewBuilder private var pageView: some View {
        switch page {
        case .snippets: SnippetsPage(model: model)
        case .links: LinksPage(model: model)
        case .searches: SearchesPage(model: model)
        case .shortNames: ShortNamesPage(model: model)
        case .keys: KeysPage(model: model)
        case .desks: DesksPage(model: model)
        case .plans: PlansPage(model: model)
        case .bar: BarPage(model: model)
        case .cloud: CloudPage(model: model, cloud: model.cloud)
        case .alfred: AlfredPage(model: model)
        case .permissions: PermissionsPage()
        case .selfCheck: SelfCheckPage(model: model)
        case .removed: RemovedPage(model: model)
        case .guide: GuideView()
        case .news: NewsView()
        }
    }
}

// MARK: - Small shared pieces

/// 0.42: the key of a list row, small and grey at its left: ⌘1…⌘9, then ⌥A…⌥Z; nothing from row 36.
private struct RowKey: View {
    let index: Int
    var id = "rowKey"
    var body: some View {
        if let label = ListKey.label(forIndex: index) {
            Text(label).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                .frame(width: 22, alignment: .leading)
                .accessibilityIdentifier("\(id)-\(index + 1)")
        } else {
            Color.clear.frame(width: 22, height: 1)
        }
    }
}

extension View {
    /// 0.42: runs `act` with the row (0-based) whose key was pressed on this page.
    fileprivate func onRowKey(_ act: @escaping (Int) -> Void) -> some View {
        onReceive(NotificationCenter.default.publisher(for: Notification.Name("rowKey"))) { note in
            if let i = note.object as? Int { act(i) }
        }
    }
}

/// "What you type": the key-style capsule.
private struct KeyCap: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.callout.monospaced())
            .padding(.horizontal, 6).padding(.vertical, 1)
            .background(Capsule().fill(Color.secondary.opacity(0.18)))
            .lineLimit(1)
    }
}

private struct PageHeader<Trailing: View>: View {
    let page: SettingsPage
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(spacing: 8) {
            Label(page.title, systemImage: page.symbol).font(.title3.bold()).foregroundStyle(page.colour)
            Spacer()
            trailing
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }
}

/// The buttons at the foot of a sheet: Remove (left, optional), Cancel, Save. Same height, same width.
private struct SheetFooter: View {
    let tint: Color
    var removeTitle: String? = nil
    var onRemove: () -> Void = {}
    /// 0.40: an optional second save button left of Cancel ("Save as new").
    var secondTitle: String? = nil
    var secondSymbol = "plus"
    var onSecond: () -> Void = {}
    var saveTitle = "Save"
    var saveID = "save"
    /// 0.42: Save and Save as new greyed out (the sheet says why, e.g. a wrong Spotify link).
    var saveDisabled = false
    /// A pick list is open on the sheet: esc closes the list and ↩ picks there, before they reach the sheet.
    var picking: Binding<Bool>? = nil
    var onSave: () -> Void
    var onCancel: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            if let removeTitle {
                Button(action: onRemove) { Label(removeTitle, systemImage: "minus.circle").frame(minWidth: 84) }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("\(saveID)-remove")
            }
            Spacer()
            if let secondTitle {
                Button(action: onSecond) { Label(secondTitle, systemImage: secondSymbol).frame(minWidth: 84) }
                    .buttonStyle(.bordered).tint(tint).disabled(saveDisabled)
                    .accessibilityIdentifier("\(saveID)-second")
            }
            Button { if picking?.wrappedValue == true { picking?.wrappedValue = false } else { onCancel() } } label: {
                HStack(spacing: 6) {
                    Label("Cancel", systemImage: "xmark")
                    Text("esc").font(.caption).foregroundStyle(.secondary)
                }
                .frame(minWidth: 84)
            }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("\(saveID)-cancel")
            // ⌘↩ saves from anywhere on the sheet, also inside a text box where ↩ is a new line.
            Button { if picking?.wrappedValue != true { onSave() } } label: {
                HStack(spacing: 6) {
                    Label(saveTitle, systemImage: "checkmark")
                    Text("⌘↩").font(.caption).foregroundStyle(.white.opacity(0.7))
                        .accessibilityIdentifier("\(saveID)-key")
                }
                .frame(minWidth: 84)
            }
                .buttonStyle(.borderedProminent).tint(tint)
                .keyboardShortcut(.return, modifiers: .command)
                .accessibilityIdentifier(saveID)
                .disabled(saveDisabled)
                .background {
                    // Plain ↩ in a one-line field still saves, as before.
                    Button("") { if picking?.wrappedValue != true { onSave() } }.keyboardShortcut(.defaultAction)
                        .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
                }
        }
    }
}

/// 0.49.2: the two marks at the right end of a Focus timer line. A ring that fills as the plan goes = this plan
/// runs now (his pick of three pictures, 29 Dec 2026); a pencil on paper in a round plum button = Edit.
struct PlanRowMarks: View {
    let run: PlanRun?   // nil = this plan does not run

    var body: some View {
        HStack(spacing: 8) {
            ZStack {   // the place stays when the plan does not run, so the columns line up
                if let run {
                    TimelineView(.periodic(from: .now, by: 5)) { _ in
                        let left = run.secondsLeft(now: Date())
                        let done = min(1, max(0, 1 - Double(left) / Double(max(1, run.totalSeconds))))
                        // The round ends reach 2 pt past the arc (3.2 % of the ring each): the arc is drawn that much
                        // shorter at both ends, so what is seen is the true share; a dot at the very start.
                        let cap = 0.032
                        ZStack {
                            Circle().stroke(Palette.plans.opacity(0.22), lineWidth: 4)
                            Circle().trim(from: done >= 1 ? 0 : cap, to: done >= 1 ? 1 : max(cap + 0.001, done - cap))
                                .stroke(Palette.plans, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                            if run.isPaused {   // 0.50: two small bars in the ring = paused
                                Image(systemName: "pause.fill").font(.system(size: 7, weight: .black)).foregroundStyle(Palette.plans)
                            }
                        }
                        .frame(width: 20, height: 20)
                        .help(run.isPaused ? "This plan is paused: \(PlanRun.minutesLeftWords(left))" : "This plan runs now: \(PlanRun.minutesLeftWords(left))")
                        .accessibilityHidden(true)   // the words beside it say it
                    }
                }
            }
            .frame(width: 28, height: 28)
            Image(systemName: "square.and.pencil").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.plans)
                .frame(width: 28, height: 28).background(Circle().fill(Palette.plans.opacity(0.16)))
                .help("Change this plan").accessibilityLabel("Edit")
        }
    }
}

/// 0.49: the bin at the end of a list line — takes that line out of the list (was the words "Take out").
/// One mark, one meaning: the bin is only ever this; "Remove" with the minus moves a whole thing to the Removed page.
struct TakeOutButton: View {
    let what: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "trash").font(.system(size: 14, weight: .medium))
                .frame(width: 24, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help("Take this \(what) out of the list")
        .accessibilityLabel("Take this \(what) out")
    }
}

/// A white symbol on a 38 pt square in a colour: the mark of one field.
struct ColourSquare: View {
    let symbol: String
    let colour: Color
    init(_ symbol: String, _ colour: Color) { self.symbol = symbol; self.colour = colour }
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 38, height: 38)
            .background(RoundedRectangle(cornerRadius: 9).fill(colour))
            .accessibilityHidden(true)
    }
}

/// A field with its own coloured icon square and coloured label, so every part of a sheet has a colour.
struct ColourField<Content: View>: View {
    let title: String
    let symbol: String
    let colour: Color
    @ViewBuilder let content: Content
    init(_ title: String, _ symbol: String, _ colour: Color, @ViewBuilder content: () -> Content) {
        self.title = title; self.symbol = symbol; self.colour = colour; self.content = content()
    }
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ColourSquare(symbol, colour)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(colour)
                content
            }
        }
    }
}

private func firstLine(_ text: String) -> String {
    text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
}

private func appIcon(path: String) -> NSImage {
    let icon = NSWorkspace.shared.icon(forFile: path)
    icon.size = NSSize(width: 20, height: 20)
    return icon
}

/// A searchable list of the apps on this Mac; the choice is the app's path.
private struct AppChooser: View {
    let apps: [AppEntry]
    @Binding var selection: String?
    let tint: Color
    @State private var search = ""
    private var shown: [AppEntry] {
        let q = search.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? apps : apps.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField("Search apps", text: $search)
                .textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                .accessibilityIdentifier("appSearch")
            List(selection: $selection) {
                ForEach(shown) { app in
                    HStack(spacing: 6) {
                        Image(nsImage: appIcon(path: app.path))
                        Text(app.name).font(.body)
                    }
                    .tag(Optional(app.path))
                }
            }
            .listStyle(.bordered)
            .frame(height: 200)
        }
    }
}

// MARK: - Snippets

private enum SnippetsSheet: Identifiable {
    case snippet(Snippet, isNew: Bool)
    case group(SnippetGroup, isNew: Bool)
    case offApps
    var id: String {
        switch self {
        case .snippet(let s, _): return "snippet-\(s.id)"
        case .group(let g, _): return "group-\(g.id)"
        case .offApps: return "offApps"
        }
    }
}

private struct SnippetsPage: View {
    @ObservedObject var model: AppModel
    @State private var selected: String?
    @State private var search = ""
    @State private var sheet: SnippetsSheet?
    @State private var showOptions = false
    @FocusState private var searchFocused: Bool

    private var groups: [SnippetGroup] { model.library.activeGroups }
    private var current: SnippetGroup? {
        groups.first { $0.id == selected } ?? groups.first
    }
    private var isSearching: Bool { !search.trimmingCharacters(in: .whitespaces).isEmpty }
    private var shown: [Snippet] {
        let q = search.trimmingCharacters(in: .whitespaces)
        if q.isEmpty {
            guard let g = current else { return [] }
            return model.library.activeSnippets.filter { $0.groupID == g.id }
        }
        return model.library.activeSnippets.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.keyword.localizedCaseInsensitiveContains(q)
                || $0.text.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            groupColumn.frame(width: 190)
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                // 0.23: a calm top row: the title, Options, and the one main button.
                HStack(spacing: 8) {
                    Label(SettingsPage.snippets.title, systemImage: SettingsPage.snippets.symbol)
                        .font(.title3.bold()).foregroundStyle(SettingsPage.snippets.colour)
                    Spacer()
                    Button { showOptions = true } label: { Label("Options", systemImage: "slider.horizontal.3") }
                        .buttonStyle(.bordered).accessibilityIdentifier("snippetOptions")
                        .popover(isPresented: $showOptions, arrowEdge: .bottom) { optionsPanel }
                    Button { newSnippet() } label: { Label("New snippet", systemImage: "plus") }
                        .buttonStyle(.borderedProminent).tint(Palette.snippets)
                        .accessibilityIdentifier("newSnippet")
                    .help("New — key N or ⌘N")
                    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newItem"))) { _ in newSnippet() }  // 0.32: N / ⌘N
                }
                if model.alfredDoubles {
                    HStack(spacing: 8) {
                        Label("Alfred is expanding snippets too — words vanish. In Alfred › Features › Snippets, untick “Automatically expand snippets by keyword”.",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(.callout).foregroundStyle(.red)
                        Spacer(minLength: 4)
                        Button { model.alfredDoubles = false } label: { Label("I fixed it", systemImage: "checkmark") }
                            .buttonStyle(.bordered).accessibilityIdentifier("alfredFixed")
                    }
                }
                // A quiet grey outline, no yellow frame (the focus ring is switched off).
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search all snippets", text: $search)
                        .textFieldStyle(.plain).multilineTextAlignment(.leading)
                        .focused($searchFocused).focusEffectDisabled()
                        .accessibilityIdentifier("snippetSearch")
                        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("setSnippetSearch"))) { note in
                            search = note.object as? String ?? ""   // check link amslaunch://snippetsearch?q=
                        }
                        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("focusSearch"))) { _ in
                            searchFocused = true
                        }
                        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("showGroup"))) { note in
                            if let id = note.object as? String { search = ""; selected = id; AppDelegate.SnippetsJump.pending = nil }
                        }
                        .onAppear {
                            if let id = AppDelegate.SnippetsJump.pending { search = ""; selected = id; AppDelegate.SnippetsJump.pending = nil }
                        }
                }
                .padding(.horizontal, 8).padding(.vertical, 5)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.35), lineWidth: 1))
                .contentShape(Rectangle()).onTapGesture { searchFocused = true }   // a click anywhere in the box types in it
                // The group's name, and its Edit group at the right (or "Results" while searching).
                HStack {
                    if search.trimmingCharacters(in: .whitespaces).isEmpty, let g = current {
                        Circle().fill(Palette.colour(named: g.colour)).frame(width: 9, height: 9)
                        Text(g.name).font(.headline).lineLimit(1)
                        Spacer()
                        Button { sheet = .group(g, isNew: false) } label: { Label("Edit group", systemImage: "pencil") }
                            .buttonStyle(.borderless).accessibilityIdentifier("editGroup")
                    } else {
                        Text("Results").font(.headline)
                        Spacer()
                    }
                }
                if shown.isEmpty {
                    Text(search.isEmpty ? "No snippets in this group yet." : "Nothing found.")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer()
                } else {
                    // 0.21: a plain scrolling column, not a List. The List never showed its first row (My snippets
                    // said 2 and showed 1; "scree", whose only match was that row, looked empty). New id = starts at the top.
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { i, s in
                                row(s, index: isSearching ? i : nil).padding(.vertical, 4).padding(.horizontal, 4)
                                    .accessibilityIdentifier("snippetRow")
                                Divider().opacity(0.4)
                            }
                        }
                    }
                    .id("\(current?.id ?? "")|\(search)")
                    .accessibilityIdentifier("snippetList")
                }
            }
            .padding(12)
        }
        // 0.37: ⌘1…⌘9 while searching open that result, as a click would.
        .onAppear { SnippetSearchState.shared.searching = isSearching }
        .onDisappear { SnippetSearchState.shared.searching = false }
        .onChange(of: search) { SnippetSearchState.shared.searching = isSearching }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("pickResult"))) { note in
            guard sheet == nil, !showOptions, let n = note.object as? Int else { return }
            if case .result(let i) = NumberKey.target(number: n, searching: isSearching, resultCount: shown.count) {
                sheet = .snippet(shown[i], isNew: false)
            }
        }
        // 0.42: with no text box in focus, row n = result n while searching, else group n (as a click).
        .onRowKey { i in
            guard sheet == nil, !showOptions else { return }
            if isSearching {
                if shown.indices.contains(i) { sheet = .snippet(shown[i], isNew: false) }
            } else if groups.indices.contains(i) {
                selected = groups[i].id
            }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .snippet(let s, let isNew): SnippetEditor(model: model, snippet: s, isNew: isNew)
            case .group(let g, let isNew): GroupEditor(model: model, group: g, isNew: isNew) { selected = $0 }
            case .offApps: OffAppsSheet(model: model)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newSnippetText"))) { note in
            newSnippet(text: note.object as? String ?? "", keyword: note.userInfo?["keyword"] as? String ?? "")
        }
    }

    /// 0.23: what used to crowd the top of the page.
    private var optionsPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { showOptions = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { sheet = .offApps } } label: { Label("Off in apps…", systemImage: "nosign") }
                .buttonStyle(.bordered).accessibilityIdentifier("offInApps")
            UndoExpansionSwitch().padding(.horizontal, -12)   // the switch has its own side padding
            if alfredRuns && !model.alfredDoubles {
                Label("Alfred runs too: keep its “Automatically expand snippets by keyword” unticked (Features › Snippets).",
                      systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: 300, alignment: .leading)
            }
        }
        .padding(12)
    }

    private var alfredRuns: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier?.hasPrefix("com.runningwithcrayons.Alfred") == true }
    }

    private func newSnippet(text: String = "", keyword: String = "") {
        guard let g = current ?? groups.first else { return }
        // A name from the first words of the marked text; the user changes it if they like.
        let name = String(firstLine(text).trimmingCharacters(in: .whitespaces).prefix(40))
        sheet = .snippet(Snippet(groupID: g.id, name: name, keyword: keyword, text: text), isNew: true)
    }

    private var groupColumn: some View {
        let counts = Dictionary(grouping: model.library.activeSnippets, by: \.groupID).mapValues(\.count)
        return VStack(alignment: .leading, spacing: 6) {
            List(selection: Binding<String?>(get: { current?.id }, set: { selected = $0; search = "" })) {
                ForEach(Array(groups.enumerated()), id: \.element.id) { i, g in
                    // 0.23: name and number only. A group that is switched off is grey and says "off".
                    HStack(spacing: 6) {
                        if !isSearching { RowKey(index: i) }   // 0.42; while searching the keys take the results
                        Circle().fill(g.isOn ? Palette.colour(named: g.colour) : Color.clear)
                            .overlay(Circle().stroke(Palette.colour(named: g.colour), lineWidth: g.isOn ? 0 : 1.5))
                            .frame(width: 9, height: 9)
                        Text(g.name).font(.body).lineLimit(1)
                        Spacer(minLength: 2)
                        Text(g.isOn ? "\(counts[g.id] ?? 0)" : "off").font(.caption).foregroundStyle(.secondary)
                    }
                    .foregroundStyle(g.isOn ? Color.primary : Color.secondary)
                    .tag(Optional(g.id))
                    .accessibilityIdentifier("group-\(g.id)")
                }
            }
            .listStyle(.sidebar)
            Button {
                let colour = GroupColour.next(after: model.library.groups.map(\.colour))
                sheet = .group(SnippetGroup(name: "", colour: colour), isNew: true)
            } label: { Label("New group", systemImage: "plus") }
                .buttonStyle(.borderless).accessibilityIdentifier("newGroup")
                .padding(.horizontal, 12).padding(.bottom, 8)
        }
    }

    private func row(_ s: Snippet, index: Int? = nil) -> some View {
        let typed = model.library.typedKeyword(of: s)
        let group = model.library.group(s.groupID)
        return Button { sheet = .snippet(s, isNew: false) } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    if let index, index < ListKey.count {   // 0.37.1: the key that opens this result, at the left; 0.42: ⌥A…⌥Z from 10
                        RowKey(index: index, id: "resultKey")
                    }
                    if !search.isEmpty, let group {
                        Circle().fill(Palette.colour(named: group.colour)).frame(width: 8, height: 8)
                    }
                    Text(s.name).font(.body).lineLimit(1)
                    if let typed, s.auto { KeyCap(text: typed) }
                    else { Text("bar only").font(.caption).foregroundStyle(.secondary) }
                }
                Text(firstLine(s.text)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct SnippetEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Snippet
    let isNew: Bool
    /// As it was when the window opened: an old clash that was not touched may still be saved.
    private let original: Snippet

    init(model: AppModel, snippet: Snippet, isNew: Bool) {
        self.model = model
        self.isNew = isNew
        self.original = snippet
        _draft = State(initialValue: snippet)
    }

    private var cleaned: Snippet {
        var s = draft
        s.keyword = s.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        s.name = s.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.name.isEmpty {
            let line = firstLine(s.text).trimmingCharacters(in: .whitespaces)
            s.name = line.isEmpty ? "Untitled" : String(line.prefix(40))
        }
        return s
    }
    private var typedLine: String {
        let s = cleaned
        guard let typed = model.library.typedKeyword(of: s) else { return "No keyword: found in the bar only." }
        return s.auto ? "You type: \(typed)" : "You type: \(typed) (only in the bar, not while typing)"
    }
    private var taken: String? { model.keywordTaken(by: cleaned) }
    /// 0.36: the keyword starts with another snippet's keyword, or is the start of one.
    private var shadow: KeywordIdeas.Shadow? { taken == nil ? KeywordIdeas.shadow(of: cleaned, in: model.library) : nil }
    /// Refused only when this window made the clash: a new snippet, or keyword, group or switch changed.
    private var shadowRefused: Bool {
        guard shadow != nil else { return false }
        if isNew { return true }
        return model.library.typedKeyword(of: cleaned) != model.library.typedKeyword(of: original) || cleaned.auto != original.auto
    }
    private var fields: [String] { Placeholders.fields(in: draft.text) }
    /// A list is open: Escape, Enter and ⌘↩ are its own.
    @State private var picking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(isNew ? "New snippet" : "Snippet", systemImage: "text.cursor")
                .font(.title3.bold()).foregroundStyle(Palette.snippets)
            ColourField("Name", "textformat", Palette.colour(named: "violet")) {
                TextField("Name", text: $draft.name).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("snippetName")
            }
            HStack(alignment: .top, spacing: 12) {
                ColourField("Keyword", "key.fill", Palette.colour(named: "orange")) {
                    TextField("Keyword", text: $draft.keyword).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                        .accessibilityIdentifier("snippetKeyword")
                    Text(typedLine).font(.caption).foregroundStyle(.secondary)
                }
                ColourField("Group", "folder.fill", groupColour) {
                    SearchPickButton(items: model.library.activeGroups.map { PickItem(id: $0.id, name: $0.name, symbol: "folder.fill") },
                                     chosen: [draft.groupID], tint: groupColour, key: "snippetGroup", isOpen: $picking) { draft.groupID = $0 }
                    Toggle("Expands while typing", isOn: $draft.auto)
                        .toggleStyle(.switch).controlSize(.small).tint(Palette.colour(named: "green"))
                        .accessibilityIdentifier("snippetAuto")
                }
            }
            ColourField("Say when done (empty = silent)", "speaker.wave.2.fill", Palette.colour(named: "green")) {
                TextField("e.g. Bank — words of your own", text: $draft.say).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("snippetSay")
                Text("Spoken aloud so you hear it worked. Pick words that are fine in public.").font(.caption).foregroundStyle(.secondary)
            }
            ColourField("Text", "doc.text.fill", Palette.snippets) {
                TextEditor(text: $draft.text)
                    .font(.body)
                    .frame(minHeight: 130)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Palette.snippets.opacity(0.6)))
                    .onKeyPress(.return, phases: .down) { press in
                        if press.modifiers.contains(.command) { if !picking { save() }; return .handled }
                        return .ignored
                    }
                    .accessibilityIdentifier("snippetText")
                HStack(spacing: 6) {
                    insert("Date", "{date}", "calendar", "blue")
                    insert("Time", "{time}", "clock", "orange")
                    insert("Clipboard", "{clipboard}", "doc.on.clipboard", "olive")
                    insert("Cursor", "{cursor}", "text.cursor", "violet")
                    insert("Ask for…", "{ask:Name}", "questionmark.bubble", "coral")
                }
                .padding(.top, 2)
            }
            if !fields.isEmpty {
                Text("Asks for: " + fields.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
            }
            if let name = taken, let typed = model.library.typedKeyword(of: cleaned) {
                Text("\(typed) is already used by “\(name)”.").font(.callout).foregroundStyle(.red)
                ideasRow
            } else if let shadow, let typed = model.library.typedKeyword(of: cleaned) {
                Text(shadow.mineIsLonger
                     ? "\(typed) can never fire: “\(shadow.name)” (\(shadow.typed)) fires first while you type."
                     : "\(typed) would fire first, so “\(shadow.name)” (\(shadow.typed)) could never fire.")
                    .font(.callout).foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("keywordShadow")
                ideasRow
            }
            SheetFooter(tint: Palette.snippets, removeTitle: isNew ? nil : "Remove",
                        onRemove: { model.setRemoved(true, snippet: draft.id); dismiss() },
                        saveID: "saveSnippet", picking: $picking, onSave: save, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 520)
    }

    private var groupColour: Color {
        Palette.colour(named: model.library.activeGroups.first { $0.id == draft.groupID }?.colour ?? "blue")
    }

    /// 0.35: free keywords close to the refused one; a click puts one in the Keyword box.
    @ViewBuilder private var ideasRow: some View {
        let ideas = KeywordIdeas.free(for: cleaned, in: model.library)
        if !ideas.isEmpty {
            HStack(spacing: 6) {
                Text("Free instead, click one:").font(.callout).foregroundStyle(.secondary)
                ForEach(ideas, id: \.self) { idea in
                    Button { draft.keyword = idea } label: { Text(typedForm(idea)).font(.callout.monospaced()) }
                        .buttonStyle(.bordered).controlSize(.small).tint(Palette.colour(named: "orange"))
                        .help("Use \(typedForm(idea)) as the keyword")
                        .accessibilityIdentifier("keywordIdea-\(idea)")
                }
            }
            .accessibilityIdentifier("keywordIdeas")
        }
    }

    /// What is really typed for a suggested keyword (the group's signs around it).
    private func typedForm(_ keyword: String) -> String {
        var s = cleaned
        s.keyword = keyword
        return model.library.typedKeyword(of: s) ?? keyword
    }

    private func insert(_ title: String, _ token: String, _ symbol: String, _ colour: String) -> some View {
        Button { draft.text += token } label: { Label(title, systemImage: symbol).frame(maxWidth: .infinity) }
            .buttonStyle(.bordered).controlSize(.small).tint(Palette.colour(named: colour))
            .accessibilityIdentifier("insert-\(title)")
    }

    private func save() {
        guard taken == nil, !shadowRefused else { return }
        model.save(snippet: cleaned)
        dismiss()
    }
}

private struct GroupEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SnippetGroup
    let isNew: Bool
    let onSaved: (String) -> Void

    init(model: AppModel, group: SnippetGroup, isNew: Bool, onSaved: @escaping (String) -> Void) {
        self.model = model
        self.isNew = isNew
        self.onSaved = onSaved
        _draft = State(initialValue: group)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(isNew ? "New group" : "Group", systemImage: "circle.fill")
                .font(.title3.bold()).foregroundStyle(Palette.snippets)
            ColourField("Name", "textformat", Palette.colour(named: "violet")) {
                TextField("Name", text: $draft.name).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("groupName")
            }
            ColourField("Colour", "paintpalette.fill", Palette.colour(named: "pink")) {
                HStack(spacing: 8) {
                    ForEach(GroupColour.names, id: \.self) { name in
                        Button { draft.colour = name } label: {
                            Circle().fill(Palette.colour(named: name)).frame(width: 20, height: 20)
                                .padding(3)
                                .overlay(Circle().stroke(draft.colour == name ? Color.primary : Color.clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(name)
                        .accessibilityIdentifier("swatch-\(name)")
                    }
                }
            }
            Toggle("On: its snippets expand while you type", isOn: $draft.isOn)
                .toggleStyle(.switch).font(.callout)
                .accessibilityIdentifier("groupOn")
            HStack(spacing: 12) {
                ColourField("Typed before every keyword", "arrow.right.to.line", Palette.colour(named: "blue")) {
                    TextField("For example ;", text: $draft.prefix).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                        .accessibilityIdentifier("groupPrefix")
                }
                ColourField("Typed after", "arrow.left.to.line", Palette.colour(named: "indigo")) {
                    TextField("Nothing", text: $draft.suffix).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                        .accessibilityIdentifier("groupSuffix")
                }
            }
            SheetFooter(tint: Palette.snippets, removeTitle: isNew ? nil : "Remove",
                        onRemove: { model.setRemoved(true, group: draft.id); dismiss() },
                        saveID: "saveGroup", onSave: save, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 440)
    }

    private func save() {
        var g = draft
        g.name = g.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if g.name.isEmpty { g.name = "New group" }
        model.save(group: g)
        onSaved(g.id)
        dismiss()
    }
}

private struct OffAppsSheet: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var adding = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Off in apps", systemImage: "nosign").font(.title3.bold()).foregroundStyle(Palette.snippets)
            Text("In these apps snippets never expand while you type.").font(.callout).foregroundStyle(.secondary)
            if model.library.offApps.isEmpty {
                Text("No apps yet.").font(.callout).foregroundStyle(.secondary).padding(.vertical, 8)
            } else {
                List {
                    ForEach(model.library.offApps, id: \.self) { id in
                        HStack(spacing: 6) {
                            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                                Image(nsImage: appIcon(path: url.path))
                                Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
                                    .font(.body)
                            } else {
                                Image(systemName: "app").foregroundStyle(.secondary)
                                Text(id).font(.body)
                            }
                            Spacer()
                            Button { model.setSnippetsOff(false, inApp: id) } label: { Label("Remove", systemImage: "minus.circle") }
                                .buttonStyle(.bordered).controlSize(.small)
                        }
                    }
                }
                .listStyle(.bordered)
                .frame(height: 200)
            }
            HStack(spacing: 8) {
                Button { adding = true } label: { Label("Add app…", systemImage: "plus").frame(minWidth: 84) }
                    .buttonStyle(.bordered).accessibilityIdentifier("addOffApp")
                Spacer()
                Button { dismiss() } label: { Label("Done", systemImage: "checkmark").frame(minWidth: 84) }
                    .buttonStyle(.borderedProminent).tint(Palette.snippets)
                    .keyboardShortcut(.cancelAction).keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("offAppsDone")
            }
        }
        .padding(14)
        .frame(width: 440)
        .sheet(isPresented: $adding) { AddOffApp(model: model) }
    }
}

private struct AddOffApp: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var choice: String?
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Add app", systemImage: "plus").font(.title3.bold()).foregroundStyle(Palette.snippets)
            AppChooser(apps: model.apps, selection: $choice, tint: Palette.snippets)
            if let problem { Text(problem).font(.callout).foregroundStyle(.red) }
            SheetFooter(tint: Palette.snippets, saveTitle: "Add", saveID: "addOffAppSave", onSave: add, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 400)
    }

    private func add() {
        guard let path = choice else { problem = "Pick an app first."; return }
        guard let id = Bundle(path: path)?.bundleIdentifier else { problem = "The Mac does not know this app by a name it can use."; return }
        model.setSnippetsOff(true, inApp: id)
        dismiss()
    }
}

// MARK: - Links

private struct LinkSheet: Identifiable {
    let link: Link
    let isNew: Bool
    var id: String { link.id }
}

private struct LinksPage: View {
    @ObservedObject var model: AppModel
    @State private var sheet: LinkSheet?
    @State private var find = ""
    private var shown: [Link] {
        let q = find.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return model.library.activeLinks }
        return model.library.activeLinks.filter { "\($0.name) \($0.keyword) \($0.target) \($0.say)".lowercased().contains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .links) {
                Button { sheet = LinkSheet(link: Link(name: "", target: ""), isNew: true) } label: {
                    Label("New link", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent).tint(Palette.links).accessibilityIdentifier("newLink")
                    .help("New — key N or ⌘N")
                    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newItem"))) { _ in sheet = LinkSheet(link: Link(name: "", target: ""), isNew: true) }  // 0.32: N / ⌘N
            }
            TextField("Search links", text: $find).textFieldStyle(.roundedBorder)
                .padding(.horizontal, 12).padding(.bottom, 4).accessibilityIdentifier("findLinks")
            if model.library.activeLinks.isEmpty {
                Text("No links yet.").font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12)
                Spacer()
            } else {
                List {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, l in
                        Button { sheet = LinkSheet(link: l, isNew: false) } label: {
                            HStack(spacing: 8) {
                                RowKey(index: i)
                                Image(systemName: TimerPlan.isSymbolName(l.symbol) ? l.symbol : symbol(l.kind)).foregroundStyle(Palette.links).frame(width: 20)
                                Text(l.name).font(.body).lineLimit(1)
                                if !l.keyword.isEmpty { KeyCap(text: l.keyword) }
                                Text(l.target).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
                .padding(.horizontal, 4)
            }
        }
        .onRowKey { i in if sheet == nil, shown.indices.contains(i) { sheet = LinkSheet(link: shown[i], isNew: false) } }
        .sheet(item: $sheet) { LinkEditor(model: model, link: $0.link, isNew: $0.isNew) }
    }

    private func symbol(_ kind: Link.Kind) -> String {
        switch kind {
        case .web: return "globe"
        case .appPage: return "app.badge"
        case .folderOrFile: return "folder"
        }
    }
}

private struct LinkEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Link
    let isNew: Bool

    init(model: AppModel, link: Link, isNew: Bool) {
        self.model = model
        self.isNew = isNew
        _draft = State(initialValue: link)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(isNew ? "New link" : "Link", systemImage: "link").font(.title3.bold()).foregroundStyle(Palette.links)
            ColourField("Name", "textformat", Palette.colour(named: "violet")) {
                TextField("Name", text: $draft.name).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("linkName")
            }
            ColourField("Short name", "key.fill", Palette.colour(named: "orange")) {
                TextField("Short name", text: $draft.keyword).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("linkShort")
            }
            ColourField("Web address, app link or folder", "link", Palette.colour(named: "blue")) {
                TextField("https://…", text: $draft.target).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("linkTarget")
            }
            IconField(symbol: $draft.symbol, plain: draft.kind == .folderOrFile ? "folder" : draft.kind == .appPage ? "app.badge" : "globe")
            ColourField("Say when done (empty = silent)", "speaker.wave.2.fill", Palette.colour(named: "green")) {
                TextField("e.g. Bank — words of your own", text: $draft.say).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("linkSay")
                Text("Spoken aloud so you hear it worked. Pick words that are fine in public.").font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Button(action: choose) { Label("Choose a folder or file…", systemImage: "folder") }
                    .buttonStyle(.bordered).accessibilityIdentifier("linkChoose")
                Button(action: tryIt) { Label("Try it", systemImage: "arrow.up.right.square") }
                    .buttonStyle(.bordered).accessibilityIdentifier("linkTry")
            }
            SheetFooter(tint: Palette.links, removeTitle: isNew ? nil : "Remove",
                        onRemove: { model.setRemoved(true, link: draft.id); dismiss() },
                        saveID: "saveLink", onSave: save, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 460)
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { draft.target = url.path }
    }

    private func tryIt() {
        let target = draft.target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else { return }
        if target.hasPrefix("/") || target.hasPrefix("~") {
            NSWorkspace.shared.open(URL(fileURLWithPath: (target as NSString).expandingTildeInPath))
        } else if let url = URL(string: target) {
            NSWorkspace.shared.open(url)
        }
    }

    private func save() {
        var l = draft
        l.name = l.name.trimmingCharacters(in: .whitespacesAndNewlines)
        l.keyword = l.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        l.target = l.target.trimmingCharacters(in: .whitespacesAndNewlines)
        if l.name.isEmpty { l.name = l.target.isEmpty ? "Untitled" : l.target }
        model.save(link: l)
        dismiss()
    }
}

// MARK: - Short names

private struct ShortNameSheet: Identifiable {
    let item: ShortName
    let isNew: Bool
    var id: String { item.id }
}

private struct ShortNamesPage: View {
    @ObservedObject var model: AppModel
    @State private var sheet: ShortNameSheet?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .shortNames) {
                Button { sheet = ShortNameSheet(item: ShortName(short: "", appPath: ""), isNew: true) } label: {
                    Label("New short name", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent).tint(Palette.shortNames).accessibilityIdentifier("newShortName")
                    .help("New — key N or ⌘N")
                    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newItem"))) { _ in sheet = ShortNameSheet(item: ShortName(short: "", appPath: ""), isNew: true) }  // 0.32: N / ⌘N
            }
            if model.library.activeShortNames.isEmpty {
                Text("No short names yet.").font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12)
                Spacer()
            } else {
                List {
                    ForEach(Array(model.library.activeShortNames.enumerated()), id: \.element.id) { i, s in
                        Button { sheet = ShortNameSheet(item: s, isNew: false) } label: {
                            HStack(spacing: 8) {
                                RowKey(index: i)
                                Image(nsImage: appIcon(path: s.appPath))
                                Text(appName(s.appPath)).font(.body).lineLimit(1)
                                KeyCap(text: s.short)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
                .padding(.horizontal, 4)
            }
        }
        .onRowKey { i in
            let all = model.library.activeShortNames
            if sheet == nil, all.indices.contains(i) { sheet = ShortNameSheet(item: all[i], isNew: false) }
        }
        .sheet(item: $sheet) { ShortNameEditor(model: model, item: $0.item, isNew: $0.isNew) }
    }

    private func appName(_ path: String) -> String {
        model.apps.first { $0.path == path }?.name
            ?? FileManager.default.displayName(atPath: path).replacingOccurrences(of: ".app", with: "")
    }
}

private struct ShortNameEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ShortName
    @State private var choice: String?
    @State private var problem: String?
    let isNew: Bool

    init(model: AppModel, item: ShortName, isNew: Bool) {
        self.model = model
        self.isNew = isNew
        _draft = State(initialValue: item)
        _choice = State(initialValue: item.appPath.isEmpty ? nil : item.appPath)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(isNew ? "New short name" : "Short name", systemImage: "abc")
                .font(.title3.bold()).foregroundStyle(Palette.shortNames)
            ColourField("App", "square.grid.2x2.fill", Palette.colour(named: "indigo")) {
                AppChooser(apps: model.apps, selection: $choice, tint: Palette.shortNames)
            }
            ColourField("Short name", "key.fill", Palette.colour(named: "orange")) {
                TextField("For example st", text: $draft.short).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("shortName")
            }
            if let problem { Text(problem).font(.callout).foregroundStyle(.red) }
            SheetFooter(tint: Palette.shortNames, removeTitle: isNew ? nil : "Remove",
                        onRemove: { model.setRemoved(true, shortName: draft.id); dismiss() },
                        saveID: "saveShortName", onSave: save, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 440)
    }

    private func save() {
        var s = draft
        s.short = s.short.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let path = choice else { problem = "Pick an app first."; return }
        guard !s.short.isEmpty else { problem = "Type the short name first."; return }
        s.appPath = path
        model.save(shortName: s)
        dismiss()
    }
}

// MARK: - The bar

private struct BarPage: View {
    @ObservedObject var model: AppModel
    @State private var atLogin = LoginItem.isOn
    @State private var speakOn = Speaker.isOn
    @State private var stepSplash = (UserDefaults.standard.object(forKey: "stepSplash") as? Bool) ?? true
    @State private var timerSparkles = (UserDefaults.standard.object(forKey: "timerSparkles") as? Bool) ?? true
    @State private var speedSound = (UserDefaults.standard.object(forKey: "speedSound") as? Bool) ?? true
    @State private var showCleanShot = (UserDefaults.standard.object(forKey: "showCleanShot") as? Bool) ?? true

    private func line(_ look: BarLook) -> String {
        switch look {
        case .slim: return "Every line says what it is, in grey."
        case .groups: return "Each kind under its own coloured heading."
        case .preview: return "A panel on the right shows the line you are on."
        }
    }
    private func id(_ look: BarLook) -> String {
        switch look {
        case .slim: return "lookSlim"
        case .groups: return "lookGroups"
        case .preview: return "lookPreview"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .bar) { EmptyView() }
            VStack(alignment: .leading, spacing: 10) {
                Text("Look of the bar").font(.headline)
                HStack(spacing: 10) {
                    ForEach(BarLook.allCases) { look in
                        let chosen = model.look == look
                        Button { model.look = look } label: {
                            VStack(spacing: 4) {
                                Image(systemName: look.symbol).font(.title2).foregroundStyle(Palette.bar)
                                Text(look.title).font(.body.bold())
                                Text(line(look)).font(.caption).foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, minHeight: 110, maxHeight: 110)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
                            .overlay(RoundedRectangle(cornerRadius: 8)
                                .stroke(chosen ? Palette.bar : Color.secondary.opacity(0.25), lineWidth: chosen ? 3 : 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(id(look))
                    }
                }
                Text("Two taps on ⌘ open the bar. Esc closes it.").font(.callout).foregroundStyle(.secondary)
                PickerKeyRow(model: model, launcher: true)
                PickerKeyRow(model: model)
                Toggle("Open at login", isOn: Binding(get: { atLogin }, set: { on in
                    LoginItem.set(on)
                    atLogin = LoginItem.isOn
                }))
                .toggleStyle(.switch)
                .accessibilityIdentifier("openAtLogin")
                Toggle("Speak my own words when a snippet, link, search or key is done", isOn: Binding(get: { speakOn }, set: { speakOn = $0; Speaker.isOn = $0 }))
                    .toggleStyle(.switch).accessibilityIdentifier("speakWhenDone")
                Toggle("Full-screen splash when a focus step ends and the next one starts", isOn: Binding(get: { stepSplash }, set: { stepSplash = $0; UserDefaults.standard.set($0, forKey: "stepSplash") }))
                    .toggleStyle(.switch).accessibilityIdentifier("stepSplash")
                Toggle("Sparkles beside the timer in the menu bar", isOn: Binding(get: { timerSparkles }, set: { timerSparkles = $0; UserDefaults.standard.set($0, forKey: "timerSparkles") }))
                    .toggleStyle(.switch).accessibilityIdentifier("timerSparkles")
                Toggle("Sound when the speed test ends", isOn: Binding(get: { speedSound }, set: { speedSound = $0; UserDefaults.standard.set($0, forKey: "speedSound") }))
                    .toggleStyle(.switch)
                    .accessibilityIdentifier("speedSound")
                Toggle("Show the CleanShot X lines", isOn: Binding(get: { showCleanShot }, set: { showCleanShot = $0; UserDefaults.standard.set($0, forKey: "showCleanShot") }))
                    .toggleStyle(.switch)
                    .accessibilityIdentifier("showCleanShot")
                Text("AMS Hand Over Mac has its own capture lines (type capture).").font(.callout).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            Spacer()
        }
        .onAppear { atLogin = LoginItem.isOn }
    }
}

// MARK: - Alfred

private struct AlfredPage: View {
    @ObservedObject var model: AppModel
    @State private var includeEmoji = true
    @State private var preview: AlfredImport.Counts?
    @State private var done: String?
    @State private var failed = false
    /// The first look at Alfred's settings is over (the Mac may ask for leave first).
    @State private var looked = false
    @State private var missing = false
    @State private var busy = false

    private func words(_ c: AlfredImport.Counts) -> String? {
        var parts: [String] = []
        if c.snippets > 0 {
            var s = "\(c.snippets) snippet\(c.snippets == 1 ? "" : "s")"
            if c.groups > 0 { s += " in \(c.groups) group\(c.groups == 1 ? "" : "s")" }
            parts.append(s)
        } else if c.groups > 0 {
            parts.append("\(c.groups) group\(c.groups == 1 ? "" : "s")")
        }
        if c.links > 0 { parts.append("\(c.links) link\(c.links == 1 ? "" : "s")") }
        return parts.isEmpty ? nil : parts.joined(separator: " and ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .alfred) { EmptyView() }
            VStack(alignment: .leading, spacing: 10) {
                Text("Copies your snippets and simple “open this page” workflows from Alfred. Nothing in Alfred is changed, and a second run only adds what is new.")
                    .font(.callout).foregroundStyle(.secondary)
                if !looked {
                    Text("Looking at Alfred's settings… If the Mac asks whether AMS Launch Mate may look into the folder, choose Allow.")
                        .font(.callout).foregroundStyle(.secondary)
                } else if missing {
                    Text("Alfred's settings were not found on this Mac.").font(.callout)
                } else {
                    Toggle("Also the emoji pack", isOn: $includeEmoji).toggleStyle(.switch)
                        .accessibilityIdentifier("alfredEmoji")
                    if let preview {
                        Text(words(preview).map { "Would add \($0)." } ?? "Everything is already here.").font(.callout)
                            .accessibilityIdentifier("alfredPreview")
                    }
                    Text("A group whose keywords are plain letters starts switched off, so ordinary words never set it off. Its snippets are still found in the bar. To use it while typing: Edit group, give it a sign to type first (such as ;), then switch the group on in Edit group.")
                        .font(.callout).foregroundStyle(.secondary)
                    Button { bringOver() } label: { Label("Bring over from Alfred", systemImage: "square.and.arrow.down") }
                        .buttonStyle(.borderedProminent).tint(Palette.alfred)
                        .accessibilityIdentifier("bringOver")
                    if failed {
                        Text("Could not write the safety copy. Nothing was changed.").font(.callout).foregroundStyle(.red)
                    } else if let done {
                        Text(done).font(.callout).foregroundStyle(Palette.colour(named: "green"))
                    }
                }
            }
            .padding(.horizontal, 12)
            Spacer()
        }
        .task(id: includeEmoji) { await refresh() }
    }

    private func refresh() async {
        let counts = await model.alfredPreview(includeEmoji: includeEmoji)
        preview = counts
        missing = counts == nil
        looked = true
    }

    private func bringOver() {
        guard !busy else { return }
        busy = true
        Task {
            switch await model.bringOverFromAlfred(includeEmoji: includeEmoji) {
            case .added(let counts):
                failed = false
                done = words(counts).map { "Added \($0)." } ?? "Everything is already here."
            case .couldNotSave:
                failed = true
                done = nil
            case .notFound:
                missing = true
            }
            await refresh()
            busy = false
        }
    }
}

// MARK: - Permissions

private struct PermissionsPage: View {
    @State private var given: [Permission: Bool] = [:]
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .permissions) { EmptyView() }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(Permission.allCases.enumerated()), id: \.element) { i, p in
                    let ok = given[p] ?? p.isGiven
                    HStack(alignment: .top, spacing: 10) {
                        RowKey(index: i)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(p.title).font(.body.bold())
                            Text(p.why).font(.callout).foregroundStyle(.secondary)
                            Text("In System Settings: \(p.listName)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if ok {
                            Label("Allowed", systemImage: "checkmark.circle").font(.callout)
                                .foregroundStyle(Palette.colour(named: "green"))
                        } else {
                            Label("Not allowed yet", systemImage: "exclamationmark.triangle").font(.callout)
                                .foregroundStyle(Palette.colour(named: "amber"))
                        }
                        Button { p.ask() } label: { Label("Allow…", systemImage: "lock.open").frame(minWidth: 70) }
                            .buttonStyle(.borderedProminent).tint(Palette.permissions)
                            .accessibilityIdentifier("allow-\(p.listName)")
                    }
                    Divider()
                }
                Text("After allowing, the Mac may need the app to be reopened.").font(.callout).foregroundStyle(.secondary)
                Button { AppDelegate.shared.reopenApp() } label: { Label("Reopen AMS Launch Mate", systemImage: "arrow.clockwise") }
                    .buttonStyle(.bordered).accessibilityIdentifier("reopenApp")
                Text("In password fields the Mac lets no app read or type keys, so snippets rest there.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            Spacer()
        }
        .onAppear(perform: check)
        .onReceive(timer) { _ in check() }
        .onRowKey { i in let all = Array(Permission.allCases); if all.indices.contains(i) { all[i].ask() } }   // 0.42: as its Allow…
    }

    private func check() {
        var now: [Permission: Bool] = [:]
        for p in Permission.allCases { now[p] = p.isGiven }
        if now != given { given = now }
    }
}

// MARK: - Self-check (0.10)

private struct SelfCheckRow: Identifiable {
    let id: String
    let title: String
    /// true = fine, false = needs a look, nil = off / not applicable
    let ok: Bool?
    let detail: String
}

private struct SelfCheckPage: View {
    @ObservedObject var model: AppModel
    @State private var rows: [SelfCheckRow] = []
    @State private var log: [String] = []
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .selfCheck) {
                Button { AppDelegate.shared.checkListenersNow(); check() } label: { Label("Check now", systemImage: "arrow.clockwise") }
                    .buttonStyle(.borderedProminent).tint(Palette.selfCheck).accessibilityIdentifier("selfCheckNow")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if model.listenerWarning {
                        HStack {
                            Label("A key listener had to be restarted more than 3 times in the last day.", systemImage: "exclamationmark.triangle.fill")
                                .font(.callout).foregroundStyle(.red)
                            Spacer()
                            Button { HealthLog.clearWarning(); model.listenerWarning = false } label: { Label("I looked", systemImage: "checkmark") }
                                .buttonStyle(.bordered).accessibilityIdentifier("clearListenerWarning")
                        }
                        Divider()
                    }
                    ForEach(rows) { row in
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(row.title).font(.body.bold())
                                Text(row.detail).font(.callout).foregroundStyle(.secondary)
                            }
                            Spacer()
                            switch row.ok {
                            case true?: Label("Fine", systemImage: "checkmark.circle").font(.callout).foregroundStyle(Palette.colour(named: "green"))
                            case false?: Label("Look at this", systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(Palette.colour(named: "amber"))
                            case nil: Label("Off", systemImage: "minus.circle").font(.callout).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("selfcheck-\(row.id)")
                        Divider()
                    }
                    Text("The log (last lines)").font(.body.bold())
                    Text(log.isEmpty ? "Nothing logged yet." : log.joined(separator: "\n"))
                        .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary).textSelection(.enabled)
                    HStack {
                        Button { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: HealthLog.path)]) } label: { Label("Show the log in Finder", systemImage: "folder") }
                            .buttonStyle(.bordered).accessibilityIdentifier("showLog")
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(log.joined(separator: "\n"), forType: .string)
                        } label: { Label("Copy the log", systemImage: "doc.on.doc") }
                            .buttonStyle(.bordered).accessibilityIdentifier("copyLog")
                    }
                }
                .padding(.horizontal, 12)
            }
        }
        .onAppear(perform: check)
        .onReceive(timer) { _ in check() }
    }

    private func check() {
        let app = AppDelegate.shared!
        var out: [SelfCheckRow] = []
        let keysOK = Permission.keys.isGiven && Permission.typing.isGiven
        out.append(SelfCheckRow(id: "permissions", title: "Permissions", ok: keysOK,
                                detail: keysOK ? "Input Monitoring and Accessibility are allowed." : "A permission is missing — see Permissions."))
        out.append(SelfCheckRow(id: "tap", title: "Two ⌘ taps and snippet keywords", ok: app.keysAreWatched,
                                detail: app.keysAreWatched ? "The listener is running." : "The listener is not running."))
        if HyperSettings.isOn {
            out.append(SelfCheckRow(id: "hyper", title: "Hyper key and your own keys", ok: app.hyperIsWatched,
                                    detail: app.hyperIsWatched ? "The watcher is running." : "The watcher is not running."))
        } else {
            out.append(SelfCheckRow(id: "hyper", title: "Hyper key", ok: nil, detail: "The switch is off (Settings › Keys)."))
        }
        let keeper = KeeperJob.stateWord
        out.append(SelfCheckRow(id: "keeper", title: "Opened again after a crash and at login", ok: keeper == "off" ? nil : keeper == "in-place",
                                detail: keeper == "in-place" ? "The keeper is in place." : keeper == "off" ? "\"Open at login\" is off." : "The keeper is not set up — quit and open the app from Applications."))
        out.append(SelfCheckRow(id: "file", title: "Your file", ok: model.notice == nil,
                                detail: model.notice ?? "Read fine. \(model.store.dailyCopyNames().count) dated safety copies are kept."))
        out.append(SelfCheckRow(id: "cloud", title: "iCloud file", ok: model.cloud.state == .damaged ? false : true,
                                detail: model.cloud.state == .damaged ? "The shared file cannot be read — see iCloud." : "No problem reported."))
        out.append(SelfCheckRow(id: "lastrun", title: "The last run", ok: !model.lastRunUnclean,
                                detail: model.lastRunUnclean ? "It ended unexpectedly (crash, kill or power loss)." : "It ended normally."))
        let n = HealthRule.recent(HealthLog.restarts, now: Date().timeIntervalSince1970).count
        out.append(SelfCheckRow(id: "restarts", title: "Listener restarts, last 24 hours", ok: n <= HealthRule.limit,
                                detail: "\(n) (a warning shows above 3)."))
        rows = out
        log = HealthLog.tail(12)
    }
}

// MARK: - Removed

private struct RemovedRow: Identifiable {
    let id: String
    let kind: String
    let name: String
    let symbol: String
    let date: Date
    let bringBack: () -> Void
}

private struct RemovedPage: View {
    @ObservedObject var model: AppModel

    private var rows: [RemovedRow] {
        var out: [RemovedRow] = []
        let lib = model.library
        for g in lib.groups { if let d = g.removedAt {
            out.append(RemovedRow(id: "g\(g.id)", kind: "Group", name: g.name, symbol: "circle.fill", date: d,
                                  bringBack: { model.setRemoved(false, group: g.id) }))
        } }
        for s in lib.snippets { if let d = s.removedAt {
            out.append(RemovedRow(id: "s\(s.id)", kind: "Snippet", name: s.name, symbol: "text.cursor", date: d,
                                  bringBack: { model.setRemoved(false, snippet: s.id) }))
        } }
        for l in lib.links { if let d = l.removedAt {
            out.append(RemovedRow(id: "l\(l.id)", kind: "Link", name: l.name, symbol: "link", date: d,
                                  bringBack: { model.setRemoved(false, link: l.id) }))
        } }
        for w in lib.searches { if let d = w.removedAt {
            out.append(RemovedRow(id: "w\(w.id)", kind: "Web search", name: w.name, symbol: "magnifyingglass", date: d,
                                  bringBack: { model.setRemoved(false, search: w.id) }))
        } }
        for k in lib.keys { if let d = k.removedAt {
            out.append(RemovedRow(id: "k\(k.id)", kind: "Key", name: "\(k.keyText) — \(OwnKeys.name(of: k, in: lib))", symbol: "keyboard", date: d,
                                  bringBack: { model.setRemoved(false, key: k.id) }))
        } }
        for k in lib.desks { if let d = k.removedAt {
            out.append(RemovedRow(id: "d\(k.id)", kind: "Desk setup", name: k.name, symbol: "menubar.dock.rectangle", date: d,
                                  bringBack: { model.setRemoved(false, desk: k.id) }))
        } }
        for p in lib.plans { if let d = p.removedAt {
            out.append(RemovedRow(id: "p\(p.id)", kind: "Focus plan", name: p.name, symbol: TimerPlan.plainSymbol, date: d,
                                  bringBack: { model.setRemoved(false, plan: p.id) }))
        } }
        for n in lib.shortNames { if let d = n.removedAt {
            out.append(RemovedRow(id: "n\(n.id)", kind: "Short name", name: n.short, symbol: "abc", date: d,
                                  bringBack: { model.setRemoved(false, shortName: n.id) }))
        } }
        return out.sorted { $0.date > $1.date }
    }

    var body: some View {
        let rows = self.rows
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .removed) { EmptyView() }
            HiddenFromBarSection()
            if rows.isEmpty {
                Text("Nothing has been removed.").font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12)
                Spacer()
            } else {
                List {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                        HStack(spacing: 8) {
                            RowKey(index: i)
                            Image(systemName: r.symbol).foregroundStyle(Palette.removed).frame(width: 20)
                            Text(r.kind).font(.caption).foregroundStyle(.secondary)
                            Text(r.name).font(.body).lineLimit(1)
                            Spacer()
                            Button(action: r.bringBack) { Label("Bring back", systemImage: "arrow.uturn.backward") }
                                .buttonStyle(.bordered).controlSize(.small)
                                .accessibilityIdentifier("bringBack-\(r.id)")
                        }
                    }
                }
                .listStyle(.plain)
                .padding(.horizontal, 4)
            }
        }
        .onRowKey { i in let rows = self.rows; if rows.indices.contains(i) { rows[i].bringBack() } }   // 0.42: as its Bring back
    }
}

// MARK: - The snippet picker's key

private struct PickerKeyRow: View {
    @ObservedObject var model: AppModel
    var launcher = false
    @State private var listening = false
    @State private var monitor: Any?
    @State private var shown = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(launcher ? "Launcher key" : "Snippet picker").font(.headline)
            HStack(spacing: 8) {
                Text(launcher ? "A key that opens the bar (the two taps on ⌘ keep working):" : "Its own key opens the bar with snippets only:").font(.callout)
                KeyCap(text: listening ? "Press the new key…" : shown)
                Button { listening ? stop() : listen() } label: {
                    Label(listening ? "Cancel" : "Change…", systemImage: listening ? "xmark" : "keyboard")
                        .frame(minWidth: 84)
                }
                .buttonStyle(.bordered).accessibilityIdentifier(launcher ? "launcherKeyChange" : "pickerKeyChange")
                Button { set(nil, letter: letter) } label: { Label("Off", systemImage: "nosign").frame(minWidth: 84) }
                    .buttonStyle(.bordered).disabled(current == nil)
                    .accessibilityIdentifier(launcher ? "launcherKeyOff" : "pickerKeyOff")
            }
            if listening {
                Text("Hold ⌘, ⌥ or ⌃ (and ⇧ if you like) and press a letter or number. Esc cancels.")
                    .font(.caption).foregroundStyle(.secondary)
            } else if launcher ? model.launcherKeyTaken : model.pickerKeyTaken {
                Label("Another app uses \(shown) already (Spotlight or Alfred?). Choose another key, or free it in that app.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(Palette.colour(named: "amber"))
            }
        }
        .onAppear { shown = text }
        .onDisappear { stop() }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("stopRecording"))) { _ in if listening { stop() } }
    }

    private func listen() {
        listening = true
        AppDelegate.recordingKey = true
        AppDelegate.shared.pausePickerKey()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if Int(event.keyCode) == 53 { stop(); return nil }   // Esc
            let mods = PickerKey.carbon(event.modifierFlags)
            let key = HotKey(keyCode: Int(event.keyCode), modifiers: mods)
            let typed = event.keyCode == 49 ? "Space" : (event.charactersIgnoringModifiers?.uppercased() ?? "")
            guard key.isUsable, !typed.isEmpty else { return nil }
            let letter = typed
            set(key, letter: letter)
            return nil
        }
    }

    private func set(_ key: HotKey?, letter: String) {
        if launcher { LauncherKey.key = key; LauncherKey.letter = letter }
        else { PickerKey.key = key; PickerKey.letter = letter }
        stop()
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        AppDelegate.shared.registerPickerKey()
        listening = false
        AppDelegate.recordingKey = false
        shown = text
    }

    private var current: HotKey? { launcher ? LauncherKey.key : PickerKey.key }
    private var letter: String { launcher ? LauncherKey.letter : PickerKey.letter }
    private var text: String { launcher ? LauncherKey.text : PickerKey.text }
}

// MARK: - Web searches

private struct SearchSheet: Identifiable {
    let search: WebSearch
    let isNew: Bool
    var id: String { search.id }
}

private struct SearchesPage: View {
    @ObservedObject var model: AppModel
    @State private var sheet: SearchSheet?
    @State private var find = ""
    private var shown: [WebSearch] {
        let q = find.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return model.library.activeSearches }
        return model.library.activeSearches.filter { "\($0.name) \($0.keyword) \($0.address) \($0.say)".lowercased().contains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .searches) {
                Button {
                    sheet = SearchSheet(search: WebSearch(name: "", keyword: "", address: "https://"), isNew: true)
                } label: { Label("New web search", systemImage: "plus") }
                    .buttonStyle(.borderedProminent).tint(Palette.searches).accessibilityIdentifier("newSearch")
                    .help("New — key N or ⌘N")
                    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newItem"))) { _ in sheet = SearchSheet(search: WebSearch(name: "", keyword: "", address: "https://"), isNew: true) }  // 0.32: N / ⌘N
            }
            Text("In the bar: the short word, a space, then the words — “g red cats”.")
                .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.bottom, 4)
            TextField("Search web searches", text: $find).textFieldStyle(.roundedBorder)
                .padding(.horizontal, 12).padding(.bottom, 4).accessibilityIdentifier("findSearches")
            if model.library.activeSearches.isEmpty {
                Text("No web searches.").font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12)
                Spacer()
            } else {
                List {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, w in
                        Button { sheet = SearchSheet(search: w, isNew: false) } label: {
                            HStack(spacing: 8) {
                                RowKey(index: i)
                                Image(systemName: "magnifyingglass").foregroundStyle(Palette.searches).frame(width: 20)
                                Text(w.name).font(.body).lineLimit(1)
                                KeyCap(text: w.keyword)
                                Text(w.address).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("search-\(w.keyword)")
                    }
                }
                .listStyle(.plain)
                .padding(.horizontal, 4)
            }
        }
        .onRowKey { i in if sheet == nil, shown.indices.contains(i) { sheet = SearchSheet(search: shown[i], isNew: false) } }
        .sheet(item: $sheet) { SearchEditor(model: model, search: $0.search, isNew: $0.isNew) }
    }
}

private struct SearchEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: WebSearch
    let isNew: Bool

    init(model: AppModel, search: WebSearch, isNew: Bool) {
        self.model = model
        self.isNew = isNew
        _draft = State(initialValue: search)
    }

    private var taken: String? {
        let k = draft.keyword.trimmingCharacters(in: .whitespaces).lowercased()
        guard !k.isEmpty else { return nil }
        return model.library.activeSearches.first { $0.id != draft.id && $0.keyword.lowercased() == k }?.name
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(isNew ? "New web search" : "Web search", systemImage: "magnifyingglass")
                .font(.title3.bold()).foregroundStyle(Palette.searches)
            ColourField("Name", "textformat", Palette.colour(named: "violet")) {
                TextField("Google", text: $draft.name).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("searchName")
            }
            ColourField("Short word (typed first, then a space)", "key.fill", Palette.colour(named: "orange")) {
                TextField("g", text: $draft.keyword).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("searchKeyword")
                if let taken {
                    Text("“\(taken)” uses this short word already.").font(.caption).foregroundStyle(Palette.colour(named: "amber"))
                }
            }
            ColourField("Address — {query} is where your words go", "magnifyingglass", Palette.colour(named: "blue")) {
                TextField("https://www.google.com/search?q={query}", text: $draft.address)
                    .textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("searchAddress")
            }
            ColourField("Say when done (empty = silent)", "speaker.wave.2.fill", Palette.colour(named: "green")) {
                TextField("e.g. Bank — words of your own", text: $draft.say).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("searchSay")
                Text("Spoken aloud so you hear it worked. Pick words that are fine in public.").font(.caption).foregroundStyle(.secondary)
            }
            Button {
                if let link = draft.url(for: "test"), let url = URL(string: link) { NSWorkspace.shared.open(url) }
            } label: { Label("Try it with “test”", systemImage: "arrow.up.right.square") }
                .buttonStyle(.bordered).accessibilityIdentifier("searchTry")
            SheetFooter(tint: Palette.searches, removeTitle: isNew ? nil : "Remove",
                        onRemove: { model.setRemoved(true, search: draft.id); dismiss() },
                        saveID: "saveSearch", onSave: save, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 460)
    }

    private func save() {
        var w = draft
        w.name = w.name.trimmingCharacters(in: .whitespacesAndNewlines)
        w.keyword = w.keyword.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "")
        w.address = w.address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !w.keyword.isEmpty, taken == nil else { return }
        if w.name.isEmpty { w.name = w.keyword }
        model.save(search: w)
        dismiss()
    }
}

// MARK: - Keys (0.4): the Hyper key and keys of their own

private struct KeySheet: Identifiable {
    let key: OwnKey
    let isNew: Bool
    var id: String { key.id }
}

private struct KeysPage: View {
    @ObservedObject var model: AppModel
    @State private var sheet: KeySheet?
    @State private var tapIsEscape = HyperSettings.tapIsEscape
    @State private var showsCard = HyperSettings.showsCard
    @State private var capsFixed = false

    private var amber: Color { Palette.colour(named: "amber") }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .keys) {
                Button { AppDelegate.shared.showCard() } label: { Label("Show the card", systemImage: "rectangle.on.rectangle").frame(minWidth: 120) }
                    .buttonStyle(.bordered).accessibilityIdentifier("showCard")
                Button { sheet = KeySheet(key: OwnKey(kind: .app, target: "", name: ""), isNew: true) } label: {
                    Label("New key", systemImage: "plus").frame(minWidth: 120)
                }
                .buttonStyle(.borderedProminent).tint(Palette.keys).accessibilityIdentifier("newKey")
                    .help("New — key N or ⌘N")
                    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newItem"))) { _ in sheet = KeySheet(key: OwnKey(kind: .app, target: "", name: ""), isNew: true) }  // 0.32: N / ⌘N
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Hyper key").font(.headline)
                Toggle("Caps Lock is the Hyper key", isOn: Binding(get: { model.hyperOn }, set: { on in
                    HyperSettings.isOn = on
                    model.hyperOn = on
                    AppDelegate.shared.applyHyper()
                }))
                .toggleStyle(.switch).accessibilityIdentifier("hyperOn")
                Text("Hold Caps Lock and press a key: it counts as ⌃⌥⇧⌘ held together. Caps Lock stops writing capitals while this is on.")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button {
                        CapsLockSwitch.clearCapsLatch()
                        capsFixed = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { capsFixed = false }
                    } label: { Label("Fix stuck capitals", systemImage: "capslock.fill") }
                    .buttonStyle(.borderedProminent).tint(Palette.keys).accessibilityIdentifier("fixCaps")
                    if capsFixed {
                        Label("Done: letters are small again.", systemImage: "checkmark.circle.fill")
                            .font(.caption).foregroundStyle(.green)
                    } else {
                        Text("Use it when everything you type comes out in CAPITAL LETTERS.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if model.hyperOn, model.hyperState == .takenByOther {
                    Label("Another tool has changed Caps Lock already. Launch Mate leaves it alone.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(amber)
                } else if model.hyperOn, model.hyperNeedsPermission {
                    Label("The Mac has not allowed “Type for you” yet (Permissions page). Until then Caps Lock does nothing.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(amber)
                }
                Toggle("A short tap is Escape", isOn: Binding(get: { tapIsEscape }, set: { tapIsEscape = $0; HyperSettings.tapIsEscape = $0 }))
                    .toggleStyle(.switch).disabled(!model.hyperOn).accessibilityIdentifier("hyperEscape")
                Toggle("Holding it for a second shows the card of your keys", isOn: Binding(get: { showsCard }, set: { showsCard = $0; HyperSettings.showsCard = $0 }))
                    .toggleStyle(.switch).disabled(!model.hyperOn).accessibilityIdentifier("hyperCard")
            }
            .padding(.horizontal, 12).padding(.bottom, 8)
            Text("Your keys").font(.headline).padding(.horizontal, 12)
            if model.library.activeKeys.isEmpty {
                Text("No keys yet. A key of its own opens an app, a link, a folder or runs an Apple Shortcut, from anywhere.")
                    .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.top, 2)
                Spacer()
            } else {
                List {
                    ForEach(Array(model.library.activeKeys.enumerated()), id: \.element.id) { i, k in
                        Button { sheet = KeySheet(key: k, isNew: false) } label: {
                            HStack(spacing: 8) {
                                RowKey(index: i)
                                KeyCap(text: k.keyText).frame(minWidth: 92, alignment: .leading)
                                Image(systemName: k.icon).foregroundStyle(Palette.keys).frame(width: 20)
                                Text(OwnKeys.name(of: k, in: model.library)).font(.body).lineLimit(1)
                                Text(k.kind.word).font(.caption).foregroundStyle(.secondary)
                                if OwnKeys.isBroken(k, in: model.library) {
                                    Label("Its link was removed", systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(amber)
                                } else if model.keysTaken.contains(k.id) {
                                    Label("Another app uses this key already", systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(amber)
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("keyRow-\(k.letter)")
                    }
                }
                .listStyle(.plain)
                .padding(.horizontal, 4)
            }
        }
        .onAppear { model.refreshShortcuts() }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newKey"))) { _ in
            sheet = KeySheet(key: OwnKey(kind: .app, target: "", name: ""), isNew: true)
        }
        .onRowKey { i in
            let all = model.library.activeKeys
            if sheet == nil, all.indices.contains(i) { sheet = KeySheet(key: all[i], isNew: false) }
        }
        .sheet(item: $sheet) { KeyEditor(model: model, key: $0.key, isNew: $0.isNew) }
    }
}

private struct KeyEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: OwnKey
    @State private var choice: String?
    @State private var typed: String
    @State private var listening = false
    @State private var monitor: Any?
    let isNew: Bool

    init(model: AppModel, key: OwnKey, isNew: Bool) {
        self.model = model
        self.isNew = isNew
        _draft = State(initialValue: key)
        _choice = State(initialValue: key.target.isEmpty ? nil : key.target)
        _typed = State(initialValue: key.kind == .web || key.kind == .place ? key.target : "")
    }

    /// What the key would open, as chosen so far ("" = nothing yet).
    private var target: String {
        switch draft.kind {
        case .app, .link, .shortcut: return choice ?? ""
        case .place, .web: return typed.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    private var name: String {
        switch draft.kind {
        case .app: return model.apps.first { $0.path == target }?.name ?? ((target as NSString).lastPathComponent as NSString).deletingPathExtension
        case .link: return model.library.links.first { $0.id == target }?.name ?? ""
        case .place: return (target as NSString).lastPathComponent
        case .web: return URL(string: target)?.host ?? target
        case .shortcut: return target
        }
    }
    private var clash: String? {
        OwnKeys.clash(of: draft, in: model.library, picker: PickerKey.key)
    }
    private var canSave: Bool { !target.isEmpty && draft.key != nil && clash == nil }
    /// A list is open: Escape, Enter and ⌘↩ are its own.
    @State private var picking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(isNew ? "New key" : "Key", systemImage: "keyboard").font(.title3.bold()).foregroundStyle(Palette.keys)
            ColourField("What it opens", "arrow.up.right.square.fill", Palette.colour(named: "blue")) {
                Picker("What it opens", selection: Binding(get: { draft.kind }, set: { kind in
                    draft.kind = kind; choice = nil; typed = ""
                })) {
                    ForEach(OwnKey.Kind.allCases, id: \.self) { Label($0.word, systemImage: $0.symbol).tag($0) }
                }
                .labelsHidden().pickerStyle(.segmented).accessibilityIdentifier("keyKind")
            switch draft.kind {
            case .app:
                AppChooser(apps: model.apps, selection: $choice, tint: Palette.keys)
            case .link:
                chooser(model.library.activeLinks.map { ($0.id, $0.name) }, what: "link", symbol: "link", empty: "No links yet (Links page).", key: "keyLink")
            case .shortcut:
                chooser(model.shortcuts.map { ($0, $0) }, what: "Shortcut", symbol: OwnKey.Kind.shortcut.symbol, empty: "No Apple Shortcuts found on this Mac.", key: "keyShortcut")
            case .place:
                HStack(spacing: 8) {
                    Button(action: choosePlace) { Label("Choose…", systemImage: "folder").frame(minWidth: 84) }
                        .buttonStyle(.bordered).accessibilityIdentifier("keyChoosePlace")
                    Text(typed.isEmpty ? "No folder or file chosen" : typed).font(.callout)
                        .foregroundStyle(typed.isEmpty ? .secondary : .primary).lineLimit(1).truncationMode(.middle)
                }
            case .web:
                TextField("https://… or a page inside an app", text: $typed)
                    .textFieldStyle(.roundedBorder).multilineTextAlignment(.leading).accessibilityIdentifier("keyWeb")
            }
            }
            IconField(symbol: $draft.symbol, plain: draft.kind.symbol)
            ColourField("Say when done (empty = silent)", "speaker.wave.2.fill", Palette.colour(named: "green")) {
                TextField("e.g. Bank — words of your own", text: $draft.say).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("keySay")
                Text("Spoken aloud so you hear it worked. Pick words that are fine in public.").font(.caption).foregroundStyle(.secondary)
            }
            ColourField("Its key", "keyboard.fill", Palette.colour(named: "sky")) {
                HStack(spacing: 8) {
                    KeyCap(text: listening ? "Press the key…" : draft.keyText)
                    Button { listening ? stopListening() : listen() } label: {
                        Label(listening ? "Cancel" : "Record key…", systemImage: listening ? "xmark" : "keyboard").frame(minWidth: 110)
                    }
                    .buttonStyle(.bordered).accessibilityIdentifier("keyRecord")
                    Button(action: tryIt) { Label("Try it", systemImage: "arrow.up.right.square").frame(minWidth: 110) }
                        .buttonStyle(.bordered).disabled(target.isEmpty).accessibilityIdentifier("keyTry")
                }
                if listening {
                    Text(model.hyperOn ? "Hold Caps Lock (Hyper), or ⌘, ⌥ or ⌃, and press a key. Esc cancels."
                                       : "Hold ⌘, ⌥ or ⌃ (and ⇧ if you like) and press a key. Esc cancels.")
                        .font(.caption).foregroundStyle(.secondary)
                } else if let clash {
                    Text("\(clash) has this key already.").font(.caption).foregroundStyle(.red)
                }
            }
            SheetFooter(tint: Palette.keys, removeTitle: isNew ? nil : "Remove",
                        onRemove: { stopListening(); model.setRemoved(true, key: draft.id); dismiss() },
                        saveID: "saveKey", picking: $picking, onSave: save, onCancel: { stopListening(); dismiss() })
                .disabled(false)
        }
        .padding(14)
        .frame(width: 560)
        .onChange(of: picking) { _, open in if open { stopListening() } }
        .onDisappear { stopListening() }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("stopRecording"))) { _ in stopListening() }
    }

    /// A link or an Apple Shortcut: both lists grow, so they are picked with search on top.
    private func chooser(_ items: [(id: String, name: String)], what: String, symbol: String, empty: String, key: String) -> some View {
        let kept = PickLines.keeping(choice, in: items.map(\.id))
        return HStack(spacing: 8) {
            SearchPickButton(items: kept.map { id in PickItem(id: id, name: items.first { $0.id == id }?.name ?? (draft.kind == .link ? "A removed link" : id), symbol: symbol) },
                             chosen: choice.map { [$0] } ?? [], label: choice == nil ? "Choose a \(what)…" : nil, tint: Palette.keys,
                             words: PickWords(empty: empty), key: key, isOpen: $picking) { choice = $0 }
        }
    }

    private func choosePlace() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { typed = url.path }
    }

    private func current() -> OwnKey {
        var k = draft
        k.target = target
        k.name = name
        return k
    }

    private func tryIt() { AppDelegate.shared.tryKey(current()) }

    private func listen() {
        listening = true
        AppDelegate.recordingKey = true
        AppDelegate.shared.pauseOwnKeys()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if Int(event.keyCode) == 53 { stopListening(); return nil }   // Esc
            let key = HotKey(keyCode: Int(event.keyCode), modifiers: PickerKey.carbon(event.modifierFlags))
            let cap = KeyNames.cap(keyCode: Int(event.keyCode), characters: event.characters(byApplyingModifiers: []))
            guard key.isUsable, !cap.isEmpty else { return nil }
            draft.key = key
            draft.letter = cap
            stopListening()
            return nil
        }
    }

    private func stopListening() {
        guard listening || monitor != nil else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        listening = false
        AppDelegate.recordingKey = false
        AppDelegate.shared.resumeOwnKeys()
    }

    private func save() {
        guard canSave else { NSSound.beep(); return }
        stopListening()
        model.save(key: current())
        dismiss()
    }
}

// MARK: - Desk setups (0.29)

private struct DeskSheet: Identifiable {
    let desk: DeskSetup
    let isNew: Bool
    var id: String { desk.id }
}

private struct DesksPage: View {
    @ObservedObject var model: AppModel
    @State private var sheet: DeskSheet?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .desks) {
                Button { sheet = DeskSheet(desk: DeskSetup(name: ""), isNew: true) } label: {
                    Label("New desk setup", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent).tint(Palette.desks).accessibilityIdentifier("newDesk")
                    .help("New — key N or ⌘N")
                    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newItem"))) { _ in sheet = DeskSheet(desk: DeskSetup(name: ""), isNew: true) }  // 0.32: N / ⌘N
            }
            Text("Type desk in the bar: each setup is a line. Return puts the iPad, brightness and apps in place.")
                .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.bottom, 4)
            if model.library.activeDesks.isEmpty {
                Text("No desk setups yet.").font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12)
                Spacer()
            } else {
                List {
                    ForEach(Array(model.library.activeDesks.enumerated()), id: \.element.id) { i, d in
                        Button { sheet = DeskSheet(desk: d, isNew: false) } label: {
                            HStack(spacing: 8) {
                                RowKey(index: i)
                                Image(systemName: "menubar.dock.rectangle").font(.title3).foregroundStyle(Palette.desks).frame(width: 24)
                                Text(d.name).font(.body).lineLimit(1)
                                Text(d.summary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                Spacer(minLength: 0)
                                Text("Edit").font(.caption).foregroundStyle(Palette.desks)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("desk-\(d.name)")
                    }
                }
                .listStyle(.plain)
                .padding(.horizontal, 4)
            }
        }
        .onRowKey { i in
            let all = model.library.activeDesks
            if sheet == nil, all.indices.contains(i) { sheet = DeskSheet(desk: all[i], isNew: false) }
        }
        .sheet(item: $sheet) { DeskEditor(model: model, desk: $0.desk, isNew: $0.isNew) }
    }
}

private struct DeskEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: DeskSetup
    @State private var choosing = false
    @State private var choice: String?
    @State private var brightnessOn: Bool
    @State private var level: Double
    @State private var rememberNote: String?
    let isNew: Bool

    init(model: AppModel, desk: DeskSetup, isNew: Bool) {
        self.model = model
        self.isNew = isNew
        _draft = State(initialValue: desk)
        _brightnessOn = State(initialValue: desk.brightness != nil)
        _level = State(initialValue: Double(desk.brightness ?? 60))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(isNew ? "New desk setup" : "Desk setup", systemImage: "menubar.dock.rectangle")
                .font(.title3.bold()).foregroundStyle(Palette.desks)
            ColourField("Name (the bar line is Desk: name)", "textformat", Palette.colour(named: "violet")) {
                TextField("e.g. Work", text: $draft.name).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("deskName")
            }
            HStack(spacing: 12) {
                ColourSquare("ipad.landscape", Palette.colour(named: "sky"))
                Picker("iPad", selection: $draft.iPad) {
                    ForEach(DeskSetup.IPad.allCases, id: \.self) { Text($0.words).tag($0) }
                }
                .accessibilityIdentifier("deskIPad")
            }
            if draft.iPad == .extended {
                HStack(spacing: 12) {
                    ColourSquare("rectangle.righthalf.inset.filled", Palette.colour(named: "indigo"))
                    Picker("Side", selection: $draft.side) {
                        ForEach(DeskSetup.Side.allCases, id: \.self) { Text($0.words).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("deskSide")
                }
            }
            HStack(spacing: 12) {
                ColourSquare("sun.max.fill", Palette.colour(named: "amber"))
                Toggle("Brightness", isOn: $brightnessOn).accessibilityIdentifier("deskBrightOn")
                Slider(value: $level, in: 0...100, step: 5).disabled(!brightnessOn).accessibilityIdentifier("deskBright")
                Text(brightnessOn ? "\(Int(level)) %" : "leave").font(.callout.monospacedDigit()).frame(width: 44, alignment: .trailing)
            }
            HStack(spacing: 8) {
                ColourSquare("square.grid.2x2.fill", Palette.colour(named: "indigo"))
                Text("Apps to open").font(.caption.weight(.semibold)).foregroundStyle(Palette.colour(named: "indigo"))
                Spacer()
                Button { choosing = true } label: { Label("Add app", systemImage: "plus") }
                    .buttonStyle(.bordered).controlSize(.small).accessibilityIdentifier("deskAddApp")
            }
            if draft.apps.isEmpty {
                Text("No apps — the setup only places the screens.").font(.caption).foregroundStyle(.secondary)
            }
            ForEach($draft.apps) { $app in
                HStack(spacing: 8) {
                    Image(nsImage: appIcon(path: app.path))
                    Text(app.name).font(.body).lineLimit(1)
                    Spacer()
                    Picker("", selection: $app.onIPad) {
                        Text("Mac").tag(false)
                        Text("iPad").tag(true)
                    }
                    .pickerStyle(.segmented).frame(width: 110)
                    .disabled(draft.iPad != .extended)
                    // 0.30: where its window goes on that screen.
                    Picker("", selection: $app.place) {
                        ForEach(DeskSetup.Place.allCases.filter { $0 != .remembered || app.frame != nil || app.place == .remembered }, id: \.self) { p in
                            Label(p.words, systemImage: p.symbol).tag(p)
                        }
                    }
                    .frame(width: 170)
                    .accessibilityIdentifier("deskPlace-\(app.name)")
                    TakeOutButton(what: "app") { draft.apps.removeAll { $0.path == app.path } }
                }
            }
            do {
                HStack(spacing: 8) {
                    Button(action: rememberLayout) { Label("Use how the windows are now", systemImage: "pin") }
                        .buttonStyle(.bordered).tint(Palette.desks).accessibilityIdentifier("deskRemember")
                    if let rememberNote { Text(rememberNote).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
                }
                Text("Arrange your windows by hand, then press it: every open app joins with \"As you placed it\" (never Launch Mate). Take out what you don't want.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if draft.iPad != .extended, draft.apps.contains(where: \.onIPad) {
                Text("Apps go to the iPad only when the iPad is an extended screen.").font(.caption).foregroundStyle(.secondary)
            }
            SheetFooter(tint: Palette.desks, removeTitle: isNew ? nil : "Remove",
                        onRemove: { model.setRemoved(true, desk: draft.id); dismiss() },
                        saveID: "saveDesk", onSave: save, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 640)
        .sheet(isPresented: $choosing) {
            VStack(alignment: .leading, spacing: 8) {
                Label("Add app", systemImage: "plus").font(.title3.bold()).foregroundStyle(Palette.desks)
                // 0.30.1: Launch Mate itself is never part of a desk.
                AppChooser(apps: model.apps.filter { !DeskEditor.isLaunchMate($0.path) }, selection: $choice, tint: Palette.desks)
                SheetFooter(tint: Palette.desks, saveTitle: "Add", saveID: "deskAppAdd", onSave: {
                    if let path = choice, !draft.apps.contains(where: { $0.path == path }) { draft.apps.append(.init(path: path)) }
                    choice = nil; choosing = false
                }, onCancel: { choice = nil; choosing = false })
            }
            .padding(14).frame(width: 380)
        }
    }

    /// 0.30: each open app's window place (as parts of its screen) and screen become its place.
    private func rememberLayout() {
        guard AXIsProcessTrusted() else { rememberNote = "Needs Accessibility — Settings › Permissions"; return }
        var notOpen: [String] = [], done = 0, added = 0
        let pad = WindowPlacer.screen(iPad: true)
        // 0.30.2: every open app with a window joins the setup too (never Launch Mate itself; not hidden apps).
        for running in NSWorkspace.shared.runningApplications where running.activationPolicy == .regular && !running.isHidden {
            guard let path = running.bundleURL?.path, !DeskEditor.isLaunchMate(path),
                  !draft.apps.contains(where: { URL(fileURLWithPath: $0.path).standardizedFileURL.path == URL(fileURLWithPath: path).standardizedFileURL.path }),
                  WindowPlacer.frame(pid: running.processIdentifier) != nil else { continue }
            draft.apps.append(.init(path: path))
            added += 1
        }
        for i in draft.apps.indices {
            let app = draft.apps[i]
            if DeskEditor.isLaunchMate(app.path) { continue }   // 0.30.1: its own window never counts
            guard let running = WindowPlacer.running(path: app.path), let frame = WindowPlacer.frame(pid: running.processIdentifier) else {
                notOpen.append(app.name); continue
            }
            let mid = NSPoint(x: frame.midX, y: frame.midY)
            let onPad = pad.map { $0.frame.contains(mid) } ?? false
            guard let screen = onPad ? pad : (NSScreen.screens.first { $0.frame.contains(mid) } ?? NSScreen.screens.first) else { continue }
            if !onPad, screen != NSScreen.screens.first { notOpen.append("\(app.name) (on another screen)"); continue }
            draft.apps[i].onIPad = onPad
            draft.apps[i].frame = DeskSetup.Place.parts(of: frame, in: screen.visibleFrame)
            draft.apps[i].place = .remembered
            done += 1
        }
        if onPadCount > 0, draft.iPad != .extended { draft.iPad = .extended }
        rememberNote = "\(done) remembered" + (added > 0 ? " · \(added) added" : "") + (notOpen.isEmpty ? "" : " · not open: " + notOpen.joined(separator: ", "))
    }
    static func isLaunchMate(_ path: String) -> Bool {
        URL(fileURLWithPath: path).standardizedFileURL.path == Bundle.main.bundleURL.standardizedFileURL.path
            || (path as NSString).lastPathComponent == "AMS Launch Mate.app"
    }
    private var onPadCount: Int { draft.apps.filter(\.onIPad).count }

    private func save() {
        var d = draft
        d.name = d.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if d.name.isEmpty { d.name = "Desk" }
        d.brightness = brightnessOn ? Int(level) : nil
        if d.iPad != .extended { d.side = .leave }
        model.save(desk: d)
        dismiss()
    }
}

// MARK: - Timer plans (0.38)

/// 0.42: the round Start button — like an engine start button: a full plum disc with a light top, a thin ring around it
/// and a white ▶ (nudged right so it looks centred). Sinks a little while pressed; brighter under the pointer.
private struct StartButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { StartDisc(configuration: configuration) }
}

private struct StartDisc: View {
    let configuration: ButtonStyleConfiguration
    @State private var hover = false   // kept in a view: a ButtonStyle cannot keep it
    var body: some View {
        configuration.label
            .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
            .offset(x: 1.5)
            .frame(width: 30, height: 30)
            .background(
                Circle().fill(LinearGradient(colors: [Palette.plans.opacity(hover ? 0.85 : 0.75), Palette.plans],
                                             startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1).padding(1.5))
            )
            .padding(3)
            .overlay(Circle().strokeBorder(Palette.plans.opacity(0.45), lineWidth: 1.5))
            .shadow(color: .black.opacity(configuration.isPressed ? 0 : 0.18), radius: 1.5, y: 1)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onHover { hover = $0 }
            .contentShape(Circle())
    }
}

private struct PlanSheet: Identifiable {
    let plan: TimerPlan
    let isNew: Bool
    var id: String { plan.id }
}

private struct PlansPage: View {
    @ObservedObject var model: AppModel
    @State private var sheet: PlanSheet?
    /// 0.50: the plan whose line the pointer is on — that line lights up, to show a click opens the plan.
    @State private var hovered: String?

    private static func blank() -> TimerPlan {
        TimerPlan(name: "", steps: [.init(name: "Work", minutes: 25, colour: "green"), .init(name: "Pause", minutes: 5, colour: "blue", warn: true)])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(page: .plans) {
                Button { sheet = PlanSheet(plan: Self.blank(), isNew: true) } label: {
                    Label("New plan", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent).tint(Palette.plans).accessibilityIdentifier("newPlan")
                .help("New — key N or ⌘N")
                .onReceive(NotificationCenter.default.publisher(for: Notification.Name("newItem"))) { _ in sheet = PlanSheet(plan: Self.blank(), isNew: true) }
                .onReceive(NotificationCenter.default.publisher(for: Notification.Name("editFirstPlan"))) { _ in   // check link plan/edit
                    if let p = model.library.activePlans.first { sheet = PlanSheet(plan: p, isNew: false) }
                }
            }
            Text("▶ starts a plan in the rocket timer, with its sound if it has one; click a plan to change it. Hyper B opens this page; typing focus in the bar works too. Click the rocket to pause, add 5 minutes, skip a step or stop.")
                .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.bottom, 4)
            if model.library.activePlans.isEmpty {
                Text("No plans yet.").font(.callout).foregroundStyle(.secondary).padding(.horizontal, 12)
                Spacer()
            } else {
                List {
                    ForEach(Array(model.library.activePlans.enumerated()), id: \.element.id) { i, p in
                      HStack(spacing: 8) {
                        RowKey(index: i)   // 0.42: the key starts this plan, as Start does
                        // 0.40: choose a plan here and start it (Hyper B opens this page).
                        // 0.50: on the plan that runs now the round button is Stop (Settings stays open).
                        let runsNow = model.planRun?.planID == p.id
                        Button { NotificationCenter.default.post(name: Notification.Name(runsNow ? "stopPlan" : "startPlan"), object: p.id) } label: {
                            Image(systemName: runsNow ? "stop.fill" : "play.fill").offset(x: runsNow ? -1.5 : 0)   // the square sits in the middle
                        }
                        .buttonStyle(StartButtonStyle())
                        .help(runsNow ? "Stops this plan" : "Starts this plan in the rocket timer and closes Settings")
                        .accessibilityLabel(runsNow ? "Stop" : "Start")
                        .accessibilityIdentifier(runsNow ? "planStop-\(p.name)" : "planStart-\(p.name)")
                        Button { sheet = PlanSheet(plan: p, isNew: false) } label: {
                            HStack(spacing: 8) {
                                Image(systemName: p.icon).font(.title3).foregroundStyle(Palette.plans).frame(width: 24)   // 0.42: its own icon
                                Text(p.name).font(.body).lineLimit(1).layoutPriority(1)
                                if !p.musicWord.isEmpty {   // 0.42: plays Spotify or a background sound while it runs
                                    Label(p.musicWord, systemImage: "music.note").font(.caption).lineLimit(1)
                                        .foregroundStyle(.secondary).help("Plays \(p.musicWord) while it runs")
                                        .accessibilityIdentifier("planMusic-\(p.name)")
                                }
                                let n = model.doneThisWeek(p.id)
                                if n > 0 {   // 0.39
                                    Label("\(n) this week", systemImage: "checkmark.circle.fill").font(.caption).lineLimit(1).fixedSize()
                                        .foregroundStyle(Palette.colour(named: "green")).accessibilityIdentifier("planWeek-\(p.name)")
                                }
                                Spacer(minLength: 0)
                                // 0.49.1: columns at the right, the same place on every line: the steps as coloured blocks
                                // (130 pt in all at most, each at least 3 pt), the steps and minutes, Running, Edit.
                                // 0.50: the plan that runs shows the steps it runs with (5 more minutes count), the done ones pale.
                                let run = model.planRun?.planID == p.id ? model.planRun : nil
                                let shown = run?.steps ?? p.steps
                                let total = max(1, shown.reduce(0) { $0 + max(1, $1.minutes) })
                                HStack(spacing: 2) {
                                    ForEach(Array(shown.prefix(40).enumerated()), id: \.offset) { n, st in
                                        RoundedRectangle(cornerRadius: 2).fill(Palette.colour(named: st.colour))
                                            .opacity(run.map { n < $0.index } == true ? 0.28 : 1)
                                            .frame(width: max(3, CGFloat(max(1, st.minutes)) * min(1.3, 126 / CGFloat(total))), height: 10)
                                    }
                                }
                                .frame(width: 136, alignment: .leading).clipped()
                                // 0.49.2: while this plan runs, the line says what is left of it, in the page's colour.
                                if let run {
                                    TimelineView(.periodic(from: .now, by: 5)) { _ in
                                        let left = PlanRun.minutesLeftWords(run.secondsLeft(now: Date()))
                                        let words = run.isPaused ? "Paused · " + left : left   // 0.50
                                        Text(words).font(.caption.monospacedDigit().weight(.semibold))
                                            .foregroundStyle(Palette.plans).lineLimit(1).minimumScaleFactor(0.8)
                                            .frame(width: 118, alignment: .trailing)
                                            .accessibilityLabel(run.isPaused ? words : "Running now, \(words)")
                                            .accessibilityIdentifier("planLeft-\(p.name)")
                                    }
                                } else {
                                    Text("\(p.steps.count) step\(p.steps.count == 1 ? "" : "s") · \(p.totalMinutes) min").font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                                        .frame(width: 118, alignment: .trailing)
                                        .accessibilityIdentifier("planLength-\(p.name)")
                                }
                                PlanRowMarks(run: run)
                            }
                            .padding(.vertical, 3).padding(.leading, 4)
                            // 0.50: the line lights up under the pointer: a click anywhere on it opens the plan.
                            .background(RoundedRectangle(cornerRadius: 7).fill(Palette.plans.opacity(hovered == p.id ? 0.10 : 0)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .onHover { inside in
                            if inside { hovered = p.id } else if hovered == p.id { hovered = nil }
                        }
                        .accessibilityIdentifier("plan-\(p.name)")
                      }
                      .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    }
                }
                .listStyle(.plain)
                .padding(.horizontal, 4)
            }
        }
        .onRowKey { i in   // 0.42: ⌘n / ⌥x does what the line's round button does: Start, or (0.50) Stop on the plan that runs
            let all = model.library.activePlans
            if sheet == nil, all.indices.contains(i) {
                let runsNow = model.planRun?.planID == all[i].id
                NotificationCenter.default.post(name: Notification.Name(runsNow ? "stopPlan" : "startPlan"), object: all[i].id)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("planCheckHover"))) { _ in   // test copies: check link plan/check-hover
            if AppModel.isDemo { hovered = model.library.activePlans.dropFirst().first?.id }
        }
        .onChange(of: sheet == nil) { _, _ in hovered = nil }   // no line stays lit behind or after the plan window
        .sheet(item: $sheet) { PlanEditor(model: model, plan: $0.plan, isNew: $0.isNew) }
    }
}

private struct PlanEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TimerPlan
    // Drag and drop: own handle + DragGesture (onMove does nothing in a Mac sheet).
    @State private var dragging: String?
    @State private var dragOffset: CGFloat = 0
    @State private var dragStartY: CGFloat = 0   // the row's middle when the drag began (its frame moves with it)
    @State private var frames: [String: CGRect] = [:]
    @State private var savedAsNew = false
    @State private var pickingIcon = false   // 0.42
    @State private var stepIconFor: String?   // 0.42: the step whose icon pop-up is open
    @State private var soundChoice: String   // 0.42: "none", "spotify" or a sound id
    @State private var trying = false   // 0.42: Listen is playing the sound
    @State private var pickingStep = false   // 0.44: the ready-made steps pop-up
    @State private var stepSearch = ""
    @FocusState private var stepSearchFocused: Bool
    @State private var editingChoices = false   // 0.44: the sheet that changes the ready-made steps
    // 0.49
    @State private var noteOpen: Set<String>   // steps whose comment box shows (those with words, and those he opened)
    @State private var takenOut: [(step: TimerPlan.Step, index: Int)] = []   // what the bin took out in the last 6 s, oldest first, for Undo
    @State private var undoToken = 0
    @State private var showInfo = false
    @State private var listHeight: CGFloat
    @State private var jumpTo: String?   // a step the list scrolls to (new, copied, brought back)
    @FocusState private var focus: Field?
    enum Field: Hashable { case name(String), note(String) }
    let isNew: Bool

    init(model: AppModel, plan: TimerPlan, isNew: Bool) {
        self.model = model
        self.isNew = isNew
        _draft = State(initialValue: plan)
        _soundChoice = State(initialValue: plan.soundID ?? (plan.music.isEmpty ? "none" : "spotify"))
        _noteOpen = State(initialValue: Set(plan.steps.filter { !$0.note.isEmpty }.map(\.id)))
        _listHeight = State(initialValue: CGFloat(plan.steps.count) * 36)
    }

    private var target: String? {
        guard let dragging else { return nil }
        let y = dragStartY + dragOffset
        return frames.first { $0.key != dragging && $0.value.minY <= y && y <= $0.value.maxY }?.key
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(isNew ? "New focus plan" : "Focus plan", systemImage: draft.icon)
                    .font(.title3.bold()).foregroundStyle(Palette.plans)
                Spacer()
                // 0.49: every explanation of this page in one place (the labels are short now).
                Button { showInfo = true } label: { Label("Info", systemImage: "info.circle") }
                    .buttonStyle(.bordered).controlSize(.small).tint(Palette.plans)
                    .help("What everything on this page does")
                    .focusable(false)   // the cursor starts in the page, not on this button
                    .accessibilityIdentifier("planInfo")
                    .popover(isPresented: $showInfo, arrowEdge: .bottom) { infoPanel }
            }
            ColourField("Name", "textformat", Palette.colour(named: "violet")) {
                TextField("e.g. Deep work", text: $draft.name).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                    .accessibilityIdentifier("planName")
            }
            // 0.42: the plan's own icon — shown on this page, in the bar and in the rocket's menu.
            ColourField("Icon", draft.icon, Self.iconTint) {
                Button { pickingIcon = true } label: {
                    Label(draft.icon == TimerPlan.plainSymbol ? "Choose an icon" : "Change icon", systemImage: draft.icon)
                }
                .buttonStyle(.bordered).tint(Self.iconTint).accessibilityIdentifier("planIconButton")
                .popover(isPresented: $pickingIcon, arrowEdge: .bottom) {
                    SymbolPicker(chosen: draft.icon, tint: Self.iconTint) { s in
                        draft.symbol = s == TimerPlan.plainSymbol ? "" : s; pickingIcon = false
                    }
                    .padding(10)
                }
            }
            // 0.42: sound while the plan runs — nothing, a Spotify playlist, or a background sound the app makes itself.
            ColourField("Sound while it runs", "music.note", Palette.colour(named: "green")) {
                HStack(spacing: 8) {
                    Picker("", selection: Binding(get: { soundChoice }, set: { new in
                        if trying { BackgroundSound.endTry(); trying = false }
                        soundChoice = new
                        draft.music = new == "none" || new == "spotify" ? "" : "sound:\(new)"
                    })) {
                        Label("Nothing", systemImage: "speaker.slash").tag("none")
                        Label("Spotify playlist", systemImage: "music.note").tag("spotify")
                        Divider()
                        ForEach(TimerPlan.sounds, id: \.id) { s in Label(s.word, systemImage: s.symbol).tag(s.id) }
                    }
                    .labelsHidden().frame(width: 170).accessibilityIdentifier("planSound")
                    if soundChoice == "spotify" {
                        TextField("Paste the link: Spotify › ⋯ › Share › Copy link to playlist", text: $draft.music)
                            .textFieldStyle(.roundedBorder).accessibilityIdentifier("planMusicLink")
                    } else if soundChoice != "none" {
                        Image(systemName: "speaker.wave.1").foregroundStyle(.secondary)
                        Slider(value: Binding(get: { Double(draft.volume) }, set: { v in
                            draft.volume = Int(v)
                            if trying { BackgroundSound.tryOut(soundChoice, volume: draft.volume) }
                        }), in: 5...100).frame(maxWidth: 200).tint(Palette.colour(named: "green")).accessibilityIdentifier("planVolume")
                        Image(systemName: "speaker.wave.3").foregroundStyle(.secondary)
                        Button {
                            if trying { BackgroundSound.endTry(); trying = false }
                            else { trying = BackgroundSound.tryOut(soundChoice, volume: draft.volume) }
                        } label: { Label(trying ? "Stop" : "Listen", systemImage: trying ? "stop.fill" : "play.fill") }
                            .buttonStyle(.bordered).tint(Palette.colour(named: "green")).accessibilityIdentifier("planListen")
                        Spacer(minLength: 0)
                    } else {
                        Spacer(minLength: 0)
                    }
                }
            }
            .onDisappear { if trying { BackgroundSound.endTry(); trying = false } }
            if soundChoice != "none" {   // 0.43
                Toggle("Quiet during breaks", isOn: $draft.quietInBreaks)
                    .padding(.leading, 46).accessibilityIdentifier("planQuietInBreaks")
                    .help("No sound in steps named Pause, Break or Rest; it comes back after")
            }
            if TimerPlan.musicValue(draft.music) == nil {
                Text("This is not a Spotify link. Copy it in Spotify: ⋯ beside the playlist › Share › Copy link to playlist.")
                    .font(.caption).foregroundStyle(.red).accessibilityIdentifier("planMusicWrong")
            }
            HStack(alignment: .top, spacing: 8) {
                ColourSquare("list.number", Palette.plans)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("Steps").font(.caption.weight(.semibold)).foregroundStyle(Palette.plans)
                        // 0.49: also when it would end; the clock moves on while the sheet is open.
                        TimelineView(.periodic(from: .now, by: 20)) { t in
                            Text(stepsLine(now: t.date)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .accessibilityIdentifier("planTotals")
                        Spacer()
                        Button { pickingStep = true } label: { Label("Add step", systemImage: "plus") }
                            .buttonStyle(.bordered).controlSize(.small).accessibilityIdentifier("planAddStep")
                            .popover(isPresented: $pickingStep, arrowEdge: .bottom) { stepPicker }
                    }
                    // 0.49: the whole plan as one bar, each step as wide as its minutes, in its colour.
                    PlanStrip(steps: draft.steps).frame(height: 12)
                }
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach($draft.steps) { $step in
                            stepRow($step).id(step.id)
                        }
                    }
                    .coordinateSpace(name: "steps")
                    .background(GeometryReader { g in Color.clear.preference(key: StepsHeight.self, value: g.size.height) })
                }
                // As tall as its steps, up to 400 points; then it scrolls.
                .frame(height: min(max(listHeight, 1), 400))
                .onPreferenceChange(StepsHeight.self) { listHeight = $0 }
                // A comment box with the cursor in it stays, also when its words are deleted.
                .onChange(of: focus) { if case .note(let id)? = focus { noteOpen.insert(id) } }
                .onChange(of: jumpTo) {
                    guard let id = jumpTo else { return }
                    // After the new line has its place in the list.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .bottom) }
                        jumpTo = nil
                    }
                }
            }
            if draft.steps.isEmpty {
                Text("Add at least one step — a plan without steps cannot be saved.").font(.caption).foregroundStyle(.red)
            }
            // 0.49: the bin has no words, so a slip gets 6 seconds to take it back.
            if let last = takenOut.last {
                HStack(spacing: 8) {
                    Image(systemName: "trash").foregroundStyle(.secondary)
                    Text(takenOut.count == 1
                         ? "\(last.step.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Step" : last.step.name) taken out"
                         : "\(takenOut.count) steps taken out")
                        .font(.callout).lineLimit(1).truncationMode(.middle)
                    Button {
                        // Newest first, so each step lands on the place it left.
                        for t in takenOut.reversed() { draft.steps = TimerPlan.putBack(t.step, at: t.index, in: draft.steps) }
                        jumpTo = last.step.id
                        takenOut = []
                    } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                        .buttonStyle(.borderedProminent).controlSize(.small).tint(Palette.plans)
                        .accessibilityIdentifier("planUndo")
                    Spacer()
                }
                .padding(.leading, 46)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("planUndoLine")
            }
            HStack(spacing: 12) {
                ColourSquare("speaker.wave.2.fill", Palette.colour(named: "green"))
                Toggle("Say each new step out loud (\"Work, 25 minutes\")", isOn: $draft.speak).accessibilityIdentifier("planSpeak")
            }
            if !Speaker.isOn {
                Text("All voices are off now: Settings › The bar › Speak my own words.").font(.caption).foregroundStyle(.secondary)
            }
            SheetFooter(tint: Palette.plans, removeTitle: isNew ? nil : "Remove",
                        onRemove: { model.setRemoved(true, plan: draft.id); dismiss() },
                        secondTitle: isNew ? nil : "Save as new", secondSymbol: "plus.square.on.square", onSecond: saveAsNew,
                        saveID: "savePlan", saveDisabled: TimerPlan.musicValue(draft.music) == nil, picking: $pickingStep, onSave: save, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 740)
        .onPreferenceChange(StepFrames.self) { frames = $0 }
        .sheet(isPresented: $editingChoices) { StepChoicesEditor(model: model) }
        // Check links of a test copy only (plan/check-info | check-takeout | check-note | check-copy | check-add).
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("planCheck"))) { n in
            guard AppModel.isDemo, let what = n.object as? String else { return }
            switch what {
            case "info": showInfo = true
            case "takeout": if draft.steps.count > 1 { takeOut(draft.steps[1].id) }
            case "note": if let s = draft.steps.first { noteOpen.insert(s.id) }
            case "copy": if draft.steps.count > 1 { copyStep(draft.steps[1].id) }
            case "takeout2": if draft.steps.count > 3 { takeOut(draft.steps[1].id); takeOut(draft.steps[2].id) }
            case "add": addOwnStep(at: draft.steps.count)
            default: break
            }
        }
    }

    /// 0.49: "8 steps · 90 min in all · ends 19:05 if you start now".
    private func stepsLine(now: Date) -> String {
        let n = draft.steps.count
        guard n > 0 else { return "No steps yet" }
        let endDate = now.addingTimeInterval(Double(draft.totalMinutes) * 60)
        let f = DateFormatter(); f.dateFormat = "HH:mm"
        var end = f.string(from: endDate)
        let cal = Calendar.current
        if cal.isDate(endDate, inSameDayAs: now) {
        } else if let tomorrow = cal.date(byAdding: .day, value: 1, to: now), cal.isDate(endDate, inSameDayAs: tomorrow) {
            end += " tomorrow"
        } else {
            f.dateFormat = "yyyy-MM-dd HH:mm"; end = f.string(from: endDate)
        }
        return "\(n) step\(n == 1 ? "" : "s") · \(draft.totalMinutes) min in all · ends \(end) if you start now"
    }

    /// 0.49: the bin — the step leaves the list; the Undo line stays 6 seconds after the last bin press
    /// and brings back every step taken out in that time.
    private func takeOut(_ id: String) {
        guard let i = draft.steps.firstIndex(where: { $0.id == id }) else { return }
        takenOut.append((draft.steps[i], i))
        if focus == .name(id) || focus == .note(id) { focus = nil }
        draft.steps.remove(at: i)
        undoToken += 1
        let mine = undoToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { if undoToken == mine { takenOut = [] } }
    }

    /// 0.49: a copy right below (looked up by id: a menu may be older than the list's order).
    private func copyStep(_ id: String) {
        guard let i = draft.steps.firstIndex(where: { $0.id == id }) else { return }
        draft.steps = TimerPlan.copied(draft.steps, at: i)
        let copy = draft.steps[i + 1]
        if !copy.note.isEmpty { noteOpen.insert(copy.id) }
        jumpTo = copy.id
    }

    /// 0.49: an empty own step at that place; the list jumps to it and the cursor sits in its name.
    private func addOwnStep(at index: Int) {
        let step = TimerPlan.Step(name: "", minutes: 5, colour: "violet")
        draft.steps.insert(step, at: min(max(0, index), draft.steps.count))
        jumpTo = step.id
        // A moment later: the pop-up or menu that asked for it has to close first, or it takes the cursor back.
        // Not when he has put the cursor somewhere else meanwhile.
        let before = focus
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { if focus == nil || focus == before { focus = .name(step.id) } }
    }

    /// 0.49: what the Info button shows — the words that stood in the labels and under the list before.
    private static let infoLines: [(symbol: String, words: String)] = [
        ("textformat", "Name: the bar line is \"Focus: name\"."),
        ("star", "Icon: shown on this page, in the bar and in the rocket's menu."),
        ("speaker.slash", "Quiet during breaks: no sound in steps named Pause, Break or Rest; it comes back after."),
        ("rectangle.split.3x1.fill", "The coloured bar: the whole plan, each step as wide as its minutes."),
        ("line.3.horizontal", "Drag ≡ to change the order."),
        ("paintpalette", "A step's colour and icon show beside the time in the menu bar. Both follow the name (Work green laptop, Pause blue cup, Movement pink walker, Prepare orange list, Clean up orange box) until you pick your own."),
        ("clock", "\"after 35 min\": when the step starts, counted from the start of the plan."),
        ("bell", "Bell: tick one or more warnings, 1 to 15 minutes before the step ends."),
        ("text.bubble", "Speech bubble: a comment for the step, shown on the splash screens."),
        ("trash", "Bin: takes the step out. Undo stays for 6 seconds."),
        ("cursorarrow.click.2", "Right-click a step's ≡ or its number: Copy this step, Add a step below, Take out."),
    ]

    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("On this page").font(.headline).foregroundStyle(Palette.plans)
            ForEach(Self.infoLines, id: \.words) { l in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: l.symbol).foregroundStyle(Palette.plans).frame(width: 22)
                    Text(l.words).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(12)
        .frame(width: 420, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("planInfoPanel")
    }

    /// 0.44: the gold of the icon field — its own colour, not the page's plum.
    static let iconTint = Palette.colour(named: "amber")

    /// 0.44: "Add step" — his ready-made steps (one click adds one), an empty own step, and the way to change the list.
    private var stepPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.library.activeStepChoices.isEmpty {
                Text("No ready-made steps yet").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Click a step to add it").font(.caption.weight(.semibold)).foregroundStyle(Palette.plans)
            }
            // More than ten: search on top, ready to type in; ↩ adds the first one found.
            if model.library.activeStepChoices.count > 10 {
                TextField("Search by name", text: $stepSearch).textFieldStyle(.roundedBorder)
                    .focused($stepSearchFocused).onAppear { stepSearchFocused = true }
                    .onSubmit { if let c = foundSteps.first, !stepSearch.isEmpty { addStep(c) } }
                    .accessibilityIdentifier("planStepSearch")
                if foundSteps.isEmpty { Text(PickWords.english.nothing(stepSearch)).font(.caption).foregroundStyle(.secondary) }
            }
            ScrollView { VStack(alignment: .leading, spacing: 6) {
            ForEach(foundSteps) { c in
                let tint = Palette.colour(named: c.colour)
                Button { addStep(c) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: TimerPlan.stepSymbol(forName: c.name)).font(.system(size: 14)).foregroundStyle(tint)
                            .frame(width: 26, height: 22)
                            .background(RoundedRectangle(cornerRadius: 5).fill(tint.opacity(0.14)))
                        Text(c.name).foregroundStyle(.primary).lineLimit(1).truncationMode(.tail)
                        Spacer(minLength: 12)
                        Text("\(c.minutes) min").monospacedDigit().foregroundStyle(.secondary)
                    }
                    .frame(width: 200).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("planPickStep-\(c.name)")
            }
            } }
            .frame(maxHeight: 320).fixedSize(horizontal: false, vertical: model.library.activeStepChoices.count <= 10)
            Divider()
            Button { pickingStep = false; addOwnStep(at: draft.steps.count) } label: {
                Label("Own step", systemImage: "square.and.pencil")
            }
            .buttonStyle(.borderless).accessibilityIdentifier("planOwnStep")
            // The pop-up closes first; the sheet opens a moment later (both at once can drop the sheet).
            Button { pickingStep = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { editingChoices = true } } label: {
                Label("Change these steps…", systemImage: "slider.horizontal.3")
            }
            .buttonStyle(.borderless).accessibilityIdentifier("planEditChoices")
        }
        .padding(10)
        .onDisappear { stepSearch = "" }
    }

    /// The ready-made steps that fit what is typed, in their own order until something is typed.
    private var foundSteps: [StepChoice] {
        let all = model.library.activeStepChoices
        return PickSearch.hits(stepSearch, in: all.map { PickItem(id: $0.id, name: $0.name) }).compactMap { hit in all.first { $0.id == hit.id } }
    }

    private func addStep(_ c: StepChoice) {
        let step = c.step(); draft.steps.append(step); jumpTo = step.id
    }

    @ViewBuilder private func stepRow(_ step: Binding<TimerPlan.Step>) -> some View {
        let id = step.wrappedValue.id
        let index = draft.steps.firstIndex { $0.id == id } ?? 0
        let n = index + 1
        let tint = Palette.colour(named: step.wrappedValue.colour)
        let hasNote = !step.wrappedValue.note.isEmpty
        let showNote = hasNote || noteOpen.contains(id)
        let starts = TimerPlan.starts(draft.steps)
        VStack(alignment: .leading, spacing: 3) {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal").font(.system(size: 15, weight: .semibold)).foregroundStyle(.secondary)
                .frame(width: 22, height: 26).contentShape(Rectangle())
                .help("Drag to change the order · right-click to copy the step or add one below")
                .gesture(DragGesture(coordinateSpace: .named("steps"))
                    .onChanged { v in
                        if dragging != id { dragging = id; dragStartY = frames[id]?.midY ?? 0 }
                        dragOffset = v.translation.height
                    }
                    .onEnded { _ in
                        if let t = target, let from = draft.steps.firstIndex(where: { $0.id == id }),
                           let to = draft.steps.firstIndex(where: { $0.id == t }) {
                            draft.steps = TimerPlan.move(draft.steps, from: from, to: to)
                        }
                        dragging = nil; dragOffset = 0
                    })
                .accessibilityIdentifier("planStepHandle-\(n)")
            Text("\(n)").font(.callout.monospacedDigit()).foregroundStyle(.secondary).frame(width: 16)
            // 0.42: the step's icon; picked by its name unless chosen here. 0.49: white on the step's full colour.
            Button { stepIconFor = id } label: {
                Image(systemName: step.wrappedValue.icon).font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white).frame(width: 26, height: 24)
                    .background(RoundedRectangle(cornerRadius: 5).fill(tint))
            }
            .buttonStyle(.plain).help("This step's icon — click to change it")
            .accessibilityIdentifier("planStepIcon-\(n)")
            .popover(isPresented: Binding(get: { stepIconFor == id }, set: { if !$0 { stepIconFor = nil } }), arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Button { step.wrappedValue.symbol = ""; stepIconFor = nil } label: {
                        Label("By its name", systemImage: TimerPlan.stepSymbol(forName: step.wrappedValue.name))
                    }
                    .buttonStyle(.bordered).controlSize(.small).accessibilityIdentifier("planStepIconByName")
                    SymbolPicker(chosen: step.wrappedValue.symbol, tint: tint) { s in
                        step.wrappedValue.symbol = s; stepIconFor = nil
                    }
                }
                .padding(10)
            }
            // 0.40.1: the colour follows the name as you type (Work green, Pause blue, Prepare pink, Clean up gold);
            // a colour picked by hand stays until the name changes again.
            TextField("Step name", text: Binding(get: { step.wrappedValue.name }, set: { new in
                step.wrappedValue.name = new
                if let c = TimerPlan.colour(forName: new, choices: model.library.stepChoices) { step.wrappedValue.colour = c }
            })).textFieldStyle(.roundedBorder)
                .focused($focus, equals: .name(id))
                .accessibilityIdentifier("planStepName-\(n)")
            // 0.49: when this step starts, counted from the plan's start.
            Text(TimerPlan.startWords(index < starts.count ? starts[index] : 0))
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                .frame(width: 80, alignment: .trailing)
                .help("When this step starts, counted from the start of the plan")
                .accessibilityIdentifier("planStepStart-\(n)")
            // Hands each typed digit over at once, so Save right after typing keeps it.
            TextField("", text: Binding(get: { String(step.wrappedValue.minutes) },
                                        set: { if let n = Int($0.filter(\.isNumber).prefix(3)) { step.wrappedValue.minutes = min(600, max(1, n)) } }))
                .textFieldStyle(.roundedBorder).frame(width: 46)
                .multilineTextAlignment(.trailing)
                .accessibilityIdentifier("planStepMinutes-\(n)")
            Text("min").font(.callout).foregroundStyle(.secondary)
            // 0.48: several warnings per step: tick the minutes before the end (1, 2, 3, 5, 10, 15).
            Menu {
                ForEach(TimerPlan.Step.warnChoices.filter { $0 * 60 < step.wrappedValue.seconds }, id: \.self) { m in
                    Toggle("\(m) min before the end", isOn: Binding(
                        get: { step.wrappedValue.warns.contains(m) },
                        set: { on in
                            var w = Set(step.wrappedValue.warns); if on { w.insert(m) } else { w.remove(m) }
                            step.wrappedValue.warns = w.sorted(by: >)
                        }))
                }
                Divider()
                Button("No warning") { step.wrappedValue.warns = [] }
            } label: {
                // Three or more would not fit the 116 points: "3 warnings" (the hover help lists them).
                Label(step.wrappedValue.warns.isEmpty ? "No warning"
                      : step.wrappedValue.warns.count > 2 ? "\(step.wrappedValue.warns.count) warnings"
                      : step.wrappedValue.warns.sorted().map(String.init).joined(separator: " + ") + " min",
                      systemImage: step.wrappedValue.warns.isEmpty ? "bell.slash" : "bell.fill")
            }
            // 0.49: one width for every line, so the names, start marks and minutes stand in columns.
            .menuStyle(.button).controlSize(.small).fixedSize().frame(width: 116, alignment: .leading)
            .help(step.wrappedValue.warns.isEmpty ? "A soft sound and a voice before this step ends — tick one or more"
                  : "Warns " + step.wrappedValue.warns.sorted().map(String.init).joined(separator: ", ") + " min before this step ends — tick one or more")
            .disabled(step.wrappedValue.minutes <= 1)   // a 1-minute step has no "last minute" to warn about
            .accessibilityIdentifier("planStepWarn-\(n)")
            StepColourDots(colour: step.colour).accessibilityIdentifier("planStepColour-\(n)")
            // 0.49: the comment box shows only when it has words or he opens it here.
            Button {
                if showNote && !hasNote { noteOpen.remove(id); if focus == .note(id) { focus = nil } }
                else { noteOpen.insert(id); DispatchQueue.main.async { focus = .note(id) } }
            } label: {
                Image(systemName: hasNote ? "text.bubble.fill" : "text.bubble").font(.system(size: 14, weight: .medium))
                    .foregroundStyle(hasNote ? AnyShapeStyle(tint) : AnyShapeStyle(.secondary))
                    .frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(hasNote ? "This step has a comment — shown on the splash screen" : "Write a comment for this step — shown on the splash screen")
            .accessibilityLabel("Comment").accessibilityIdentifier("planStepNoteButton-\(n)")
            TakeOutButton(what: "step") { takeOut(id) }
                .accessibilityIdentifier("planStepRemove-\(n)")
        }
            // 0.48: an optional comment, shown on this step's splash screens.
            if showNote {
                TextField("Comment — shown on the splash screen", text: step.note)
                    .textFieldStyle(.roundedBorder).font(.callout)
                    .focused($focus, equals: .note(id))
                    .padding(.leading, 88)
                    .accessibilityIdentifier("planStepNote-\(n)")
            }
        }
        .padding(.vertical, 3).padding(.leading, 10).padding(.trailing, 6)
        // 0.49: the line in a soft tint of its own colour, a full-colour edge at the left; plum frame = where a drag lands.
        .background(
            RoundedRectangle(cornerRadius: 6).fill(tint.opacity(0.13))
                .overlay(alignment: .leading) { Rectangle().fill(tint).frame(width: 4) }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(target == id ? Palette.plans : Color.clear, lineWidth: 2))
        )
        .background(GeometryReader { g in Color.clear.preference(key: StepFrames.self, value: [id: g.frame(in: .named("steps"))]) })
        .contentShape(Rectangle())
        .contextMenu {
            Button { copyStep(id) } label: { Label("Copy this step", systemImage: "plus.square.on.square") }
            Button { addOwnStep(at: (draft.steps.firstIndex { $0.id == id } ?? draft.steps.count - 1) + 1) } label: {
                Label("Add a step below", systemImage: "plus")
            }
            Divider()
            Button { takeOut(id) } label: { Label("Take out", systemImage: "trash") }
        }
        .offset(y: dragging == id ? dragOffset : 0)
        .zIndex(dragging == id ? 1 : 0)
    }

    /// 0.40: the window's plan stays as it was saved; what you see becomes a new plan (same name → "… copy").
    private func saveAsNew() {
        guard !savedAsNew, TimerPlan.musicValue(draft.music) != nil else { return }   // one new plan per click; 0.42 no wrong link
        let p = draft.cleaned()
        guard !p.steps.isEmpty else { return }
        savedAsNew = true
        model.save(plan: p.asNew(among: model.library.activePlans.map(\.name)))
        dismiss()
    }

    private func save() {
        guard TimerPlan.musicValue(draft.music) != nil else { return }   // 0.42: the red line says why
        let p = draft.cleaned()
        guard !p.steps.isEmpty else { return }
        model.save(plan: p)
        // 0.42: the plan that runs now plays its new sound and volume at once (none for Spotify or Nothing;
        // a new Spotify playlist counts from its next start).
        if !isNew, model.planRun?.planID == p.id, !AppModel.isDemo {
            trying = false
            NotificationCenter.default.post(name: Notification.Name("runningPlanSaved"), object: p)   // 0.43: AppDelegate applies it
        }
        dismiss()
    }
}

/// 0.44: the six step colours as dots to click (was a menu); the chosen one has a ring.
private struct StepColourDots: View {
    @Binding var colour: String
    var body: some View {
        HStack(spacing: 1) {
            ForEach(TimerPlan.colours, id: \.self) { c in
                Button { colour = c } label: {
                    Circle().fill(Palette.colour(named: c)).frame(width: 13, height: 13)
                        .padding(2.5)
                        .overlay(Circle().stroke(colour == c ? Color.primary : Color.clear, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .help(TimerPlan.colourWord(c))
                .accessibilityLabel(TimerPlan.colourWord(c))
            }
        }
    }
}

/// 0.44: change the ready-made steps the plan editor offers (name, minutes, colour; add, take out). Cancel / Save.
private struct StepChoicesEditor: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: [StepChoice]
    @State private var original: [StepChoice]   // as the sheet opened (kept when the window redraws): only what he changed is written (a sync meanwhile is kept)

    init(model: AppModel) {
        self.model = model
        let now = model.library.activeStepChoices
        _original = State(initialValue: now)
        _draft = State(initialValue: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Ready-made steps", systemImage: "list.bullet.rectangle")
                    .font(.title3.bold()).foregroundStyle(Palette.plans)
                Spacer()
                Button { draft.append(StepChoice(name: "", minutes: 5, colour: "violet")) } label: { Label("Add step", systemImage: "plus") }
                    .buttonStyle(.bordered).controlSize(.small).accessibilityIdentifier("choiceAdd")
            }
            Text("These come up under Add step in every focus plan, on all your Macs. Plans you made keep their own steps.")
                .font(.caption).foregroundStyle(.secondary)
            ScrollView { VStack(spacing: 6) {
            ForEach($draft) { $c in
                let n = (draft.firstIndex { $0.id == c.id } ?? 0) + 1
                HStack(spacing: 8) {
                    Image(systemName: TimerPlan.stepSymbol(forName: c.name)).font(.system(size: 14))
                        .foregroundStyle(Palette.colour(named: c.colour)).frame(width: 26, height: 24)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Palette.colour(named: c.colour).opacity(0.14)))
                    TextField("Step name", text: $c.name).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("choiceName-\(n)")
                    TextField("", text: Binding(get: { String(c.minutes) },
                                                set: { if let v = Int($0.filter(\.isNumber).prefix(3)) { c.minutes = min(600, max(1, v)) } }))
                        .textFieldStyle(.roundedBorder).frame(width: 46).multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("choiceMinutes-\(n)")
                    Text("min").font(.callout).foregroundStyle(.secondary)
                    StepColourDots(colour: $c.colour)
                    TakeOutButton(what: "step") { draft.removeAll { $0.id == c.id } }
                        .accessibilityIdentifier("choiceRemove-\(n)")
                }
            }
            } }
            .frame(maxHeight: 400).fixedSize(horizontal: false, vertical: draft.count <= 10)
            if draft.isEmpty {
                Text("No ready-made steps: Add step then only offers an own step.").font(.caption).foregroundStyle(.secondary)
            }
            SheetFooter(tint: Palette.plans, saveID: "saveChoices", onSave: save, onCancel: { dismiss() })
        }
        .padding(14)
        .frame(width: 520)
    }

    private func save() {
        model.save(stepChoices: draft.map { $0.cleaned() }, from: original)
        dismiss()
    }
}

/// 0.49: the height of the step list's content, so the list is as tall as its steps (up to a limit).
private struct StepsHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// 0.49: the whole plan as one bar — each step as wide as its minutes (`TimerPlan.barParts`), in its colour.
private struct PlanStrip: View {
    let steps: [TimerPlan.Step]
    var body: some View {
        GeometryReader { g in
            let parts = TimerPlan.barParts(steps, width: g.size.width)
            HStack(spacing: 2) {
                ForEach(Array(steps.enumerated()), id: \.element.id) { i, s in
                    RoundedRectangle(cornerRadius: 3).fill(Palette.colour(named: s.colour))
                        .frame(width: i < parts.count ? parts[i] : 0)
                        .help("\(i + 1) · \(s.name.isEmpty ? "Step" : s.name) · \(max(1, s.minutes)) min")
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("The plan as one bar: each step as wide as its minutes")
        .accessibilityIdentifier("planStrip")
    }
}

private struct StepFrames: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) { value.merge(nextValue()) { $1 } }
}
