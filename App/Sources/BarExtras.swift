import SwiftUI
import AppKit
import LaunchCore

/// Lines the owner hid from the bar for good (0.19). Kept on this Mac only, in `hidden.json` in the app's data folder.
@MainActor
final class HiddenState: ObservableObject {
    static let shared = HiddenState()

    @Published private(set) var lines: HiddenLines

    private init() { lines = HiddenLines.load(from: AppModel.dataFolder) }

    /// The lines without the hidden ones.
    func filtered(_ all: [Candidate]) -> [Candidate] { lines.filter(all) }

    /// False = the line cannot be hidden, or the file could not be written (then nothing changes).
    func hide(_ line: Candidate) -> Bool {
        var next = lines
        guard next.hide(line) else { return false }
        guard (try? next.save(to: AppModel.dataFolder)) != nil else { return false }
        lines = next
        return true
    }

    func bringBack(id: String) {
        var next = lines
        next.bringBack(id: id)
        guard (try? next.save(to: AppModel.dataFolder)) != nil else { return }
        lines = next
    }
}

/// The last text that was in the bar's field when it closed after a pick or Esc; kept across restarts in the app's own settings.
enum LastBarText {
    static var value: String {
        get { UserDefaults.standard.string(forKey: "lastBarText") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "lastBarText") }
    }
}

/// Settings › Snippets: Backspace right after a snippet typed itself brings the keyword back (key `undoExpansion`, on by default).
struct UndoExpansionSwitch: View {
    @AppStorage("undoExpansion") private var on = true

    var body: some View {
        Toggle("Backspace right after a snippet brings the keyword back", isOn: $on)
            .toggleStyle(.switch).font(.callout)
            .accessibilityIdentifier("undoExpansion")
            .padding(.horizontal, 12).padding(.bottom, 4)
    }
}

/// Settings › Removed: the lines hidden from the bar with ⌃⌫, each with "Bring back".
struct HiddenFromBarSection: View {
    @ObservedObject private var hidden = HiddenState.shared

    var body: some View {
        if !hidden.lines.items.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Hidden from the bar").font(.headline).foregroundStyle(Palette.removed)
                    .accessibilityIdentifier("hiddenFromBar")
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(hidden.lines.items.sorted { $0.date > $1.date }) { item in
                            HStack(spacing: 8) {
                                Image(systemName: "eye.slash").foregroundStyle(Palette.removed).frame(width: 20)
                                Text(item.kind).font(.caption).foregroundStyle(.secondary)
                                Text(item.name).font(.body).lineLimit(1)
                                Spacer()
                                Button { hidden.bringBack(id: item.id) } label: { Label("Bring back", systemImage: "arrow.uturn.backward") }
                                    .buttonStyle(.bordered).controlSize(.small)
                                    .accessibilityIdentifier("bringBackHidden-\(item.id)")
                            }
                        }
                    }
                }
                .frame(maxHeight: 180)
            }
            .padding(.horizontal, 12).padding(.bottom, 8)
        }
    }
}
