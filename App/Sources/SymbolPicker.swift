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

/// 0.45: the icon pop-up: a search box over all SF Symbols; empty box = the usual choices.
struct SymbolPicker: View {
    let chosen: String
    let tint: Color
    let onPick: (String) -> Void
    @State private var text = ""
    @State private var found: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Search all Apple icons: cup, run, book …", text: $text)
                .textFieldStyle(.roundedBorder).frame(width: 300)
                .accessibilityIdentifier("symbolSearch")
                .onChange(of: text) { _, t in found = SymbolCatalog.search(t) }
            Text(text.isEmpty ? "Usual icons — or type to search \(SymbolCatalog.all.count) icons"
                 : found.isEmpty ? "No icon for \"\(text)\"" : "\(found.count == 600 ? "600+" : String(found.count)) icons")
                .font(.caption).foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 4), count: 8), spacing: 4) {
                    ForEach(text.isEmpty ? TimerPlan.symbols : found, id: \.self) { s in
                        let on = chosen == s
                        Button { onPick(s) } label: {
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
