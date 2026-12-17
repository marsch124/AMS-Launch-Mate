import SwiftUI
import AppKit
import LaunchCore

/// 0.45: all of Apple's SF Symbols this Mac has, with Apple's own search words, read from the system's symbol list.
/// Symbols Apple keeps for its own products (iPhone, iCloud …) and right-to-left copies are left out.
enum SymbolCatalog {
    private static let folder = "/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/"
    private static func plist(_ name: String) -> Any? {
        guard let d = FileManager.default.contents(atPath: folder + name) else { return nil }
        return try? PropertyListSerialization.propertyList(from: d, format: nil)
    }
    static let all: [String] = {
        // Without Apple's list of restricted symbols nothing beyond the usual 30 is offered (licence).
        guard let r = plist("symbol_restrictions.strings") as? [String: Any], let names = plist("symbol_order.plist") as? [String]
        else { return TimerPlan.symbols }
        var seen = Set<String>()
        return names.filter { !r.keys.contains($0) && !$0.hasSuffix(".rtl") && !$0.contains(".rtl.")
            && TimerPlan.isSymbolName($0) && seen.insert($0).inserted }
    }()
    /// Each name with its parts and Apple's search words, lower case, made once.
    private static let index: [(name: String, parts: [String])] = {
        let words = (plist("symbol_search.plist") as? [String: [String]]) ?? [:]
        return all.map { n in (n, n.split(separator: ".").map(String.init) + (words[n] ?? []).map { $0.lowercased() }) }
    }()

    /// Every typed word must start a part of the name ("cup" → cup.and.saucer) or one of Apple's search words.
    /// Names that start with the first word come first.
    static func search(_ text: String, limit: Int = 600) -> [String] {
        let typed = text.lowercased().split(whereSeparator: { $0 == " " || $0 == "." }).map(String.init)
        guard let first = typed.first else { return [] }
        var front: [String] = [], rest: [String] = []
        for e in index where typed.allSatisfy({ t in e.parts.contains { $0.hasPrefix(t) } }) {
            if e.name.hasPrefix(first) { front.append(e.name) } else { rest.append(e.name) }
        }
        return Array((front + rest).prefix(limit))
    }
}

/// 0.46: the last icons picked on this Mac, newest first (at most 16).
enum RecentSymbols {
    private static let key = "recentSymbols"
    static var list: [String] { (UserDefaults.standard.stringArray(forKey: key) ?? []).filter(TimerPlan.isSymbolName) }
    static func add(_ s: String) {
        guard TimerPlan.isSymbolName(s) else { return }
        UserDefaults.standard.set(Array(([s] + list.filter { $0 != s }).prefix(16)), forKey: key)
    }
}

/// 0.46: an "Icon" field for links and keys: the icon now, Change icon (search pop-up), Plain (back to the kind's icon).
struct IconField: View {
    @Binding var symbol: String
    let plain: String
    @State private var picking = false
    var body: some View {
        let tint = Palette.colour(named: "amber")
        ColourField("Icon (in the bar and the lists)", TimerPlan.isSymbolName(symbol) ? symbol : plain, tint) {
            HStack(spacing: 8) {
                Button { picking = true } label: { Label("Change icon", systemImage: TimerPlan.isSymbolName(symbol) ? symbol : plain) }
                    .buttonStyle(.bordered).tint(tint).accessibilityIdentifier("iconButton")
                    .popover(isPresented: $picking, arrowEdge: .bottom) {
                        SymbolPicker(chosen: symbol, tint: tint) { s in symbol = s; picking = false }.padding(10)
                    }
                if !symbol.isEmpty {
                    Button("Plain") { symbol = "" }.buttonStyle(.borderless).help("Back to the usual icon").accessibilityIdentifier("iconPlain")
                }
            }
        }
    }
}

/// 0.45: the icon pop-up: a search box over all SF Symbols; empty box = the usual choices.
struct SymbolPicker: View {
    let chosen: String
    let tint: Color
    let onPick: (String) -> Void
    @State private var recent: [String] = RecentSymbols.list   // as the pop-up opened (no reordering while open)
    /// Empty box: recent ones first, then the usual 30 not already shown.
    private var usual: [String] { recent + TimerPlan.symbols.filter { !recent.contains($0) } }
    @State private var text = ""
    @State private var found: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Search all Apple icons: cup, run, book …", text: $text)
                .textFieldStyle(.roundedBorder).frame(width: 300)
                .accessibilityIdentifier("symbolSearch")
                .onChange(of: text) { _, t in found = SymbolCatalog.search(t) }
            Text(text.isEmpty ? (recent.isEmpty ? "Usual icons" : "Your recent icons first, then the usual ones") + " — or type to search \(SymbolCatalog.all.count) icons"
                 : found.isEmpty ? "No icon for \"\(text)\"" : "\(found.count == 600 ? "600+" : String(found.count)) icons")
                .font(.caption).foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 4), count: 8), spacing: 4) {
                    ForEach(text.isEmpty ? usual : found, id: \.self) { s in
                        let on = chosen == s
                        Button { RecentSymbols.add(s); onPick(s) } label: {
                            Image(systemName: s).font(.system(size: 16)).frame(width: 34, height: 30)
                                .foregroundStyle(on ? Color.white : tint)
                                .background(RoundedRectangle(cornerRadius: 6).fill(on ? tint : tint.opacity(0.12)))
                        }
                        .buttonStyle(.plain).help(s)
                        .accessibilityIdentifier("symbol-\(s)")
                    }
                }
            }
            .frame(width: 300, height: 230)
        }
    }
}
