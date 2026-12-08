import Foundation

// MARK: Backspace after a snippet brings the keyword back (0.19)

/// What was typed for the snippet that just expanded by its keyword.
public struct ExpansionMemory: Equatable {
    /// What the owner typed (group sign + keyword + suffix).
    public let typed: String
    /// How many characters the snippet's text put in.
    public let length: Int
    /// How many more characters to erase after the owner's own Backspace has taken one.
    public var eraseAfterBackspace: Int { max(0, length - 1) }
}

public enum UndoExpansion {
    /// Only an expansion by keyword, and not a snippet with {cursor} or {ask:…}: those cannot be undone cleanly.
    public static func memory(typed: String, snippetText: String, rendered: Rendered, byKeyword: Bool) -> ExpansionMemory? {
        guard byKeyword, !typed.isEmpty, !rendered.text.isEmpty, rendered.cursorBack == nil,
              !snippetText.contains("{cursor"), Placeholders.fields(in: snippetText).isEmpty else { return nil }
        return ExpansionMemory(typed: typed, length: rendered.text.count)
    }

    /// The very next key after an expansion: undo only for a plain Backspace, with the switch on.
    public static func shouldUndo(_ last: ExpansionMemory?, backspace: Bool, withModifiers: Bool, enabled: Bool) -> Bool {
        last != nil && backspace && !withModifiers && enabled
    }
}

// MARK: ↑ in the empty bar brings back the last text (0.19)

public enum LastText {
    public static let hintLimit = 24

    /// "↑ last: invoice 2026" (the text cut to 24 letters, with "…" when cut); nil = nothing to bring back.
    public static func hint(_ last: String) -> String? {
        let t = last.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        return "↑ last: " + (t.count > hintLimit ? String(t.prefix(hintLimit)) + "…" : t)
    }

    /// ↑ fills the field only when it is empty, no arrow key was used since the bar opened, and there is a last text.
    public static func recalls(typed: String, arrowUsed: Bool, last: String) -> Bool {
        typed.isEmpty && !arrowUsed && !last.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

// MARK: Lines hidden from the bar for good (0.19)

public struct HiddenLine: Codable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var kind: String
    public var date: Date
    public init(id: String, name: String, kind: String, date: Date) { self.id = id; self.name = name; self.kind = kind; self.date = date }
}

public struct HiddenLines: Equatable {
    public var items: [HiddenLine] = []
    public init(items: [HiddenLine] = []) { self.items = items }

    /// Launch Mate's own settings lines must always stay reachable.
    static let never: Set<String> = ["action:ownsettings", "command:settings"]

    /// Apps and Mac lines (commands, System Settings pages, CleanShot, Apple Shortcuts) may be hidden;
    /// the owner's own things (snippets, links, short names, searches, keys) have Remove instead.
    public static func canHide(_ c: Candidate) -> Bool {
        (c.kind == .app || c.kind == .command) && !never.contains(c.id)
            && !["quit:", "para:", "bt:"].contains(where: { c.id.hasPrefix($0) })   // lines made from what is typed
    }

    /// The word for the Removed page.
    public static func kindWord(of c: Candidate) -> String {
        if c.kind == .app { return "App" }
        if c.id.hasPrefix("action:settings.") { return "System Settings page" }
        if c.id.hasPrefix("action:cleanshot.") { return "CleanShot" }
        if c.id.hasPrefix("shortcut:") { return "Apple Shortcut" }
        return "Command"
    }

    public var ids: Set<String> { Set(items.map(\.id)) }

    @discardableResult
    public mutating func hide(_ c: Candidate, now: Date = Date()) -> Bool {
        guard Self.canHide(c), !items.contains(where: { $0.id == c.id }) else { return false }
        items.append(HiddenLine(id: c.id, name: c.title, kind: Self.kindWord(of: c), date: now))
        return true
    }

    public mutating func bringBack(id: String) { items.removeAll { $0.id == id } }

    /// The lines without the hidden ones.
    public func filter(_ lines: [Candidate]) -> [Candidate] {
        guard !items.isEmpty else { return lines }
        let hidden = ids
        return lines.filter { !hidden.contains($0.id) }
    }

    // hidden.json, on this Mac only, in the app's data folder.
    private struct File: Codable { var format = 1; var hidden: [HiddenLine] }

    public static func file(in folder: URL) -> URL { folder.appendingPathComponent("hidden.json") }

    public static func load(from folder: URL) -> HiddenLines {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: file(in: folder)) else { return HiddenLines() }
        guard let f = try? dec.decode(File.self, from: data) else {
            // Unreadable: kept aside under its own name, so the next hide never writes over it.
            let aside = folder.appendingPathComponent("hidden-unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: file(in: folder), to: aside)
            return HiddenLines()
        }
        return HiddenLines(items: f.hidden)
    }

    public func save(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(File(hidden: items)).write(to: Self.file(in: folder), options: .atomic)
    }
}
