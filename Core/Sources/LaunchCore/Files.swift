import Foundation

// File search in the bar (0.3): what the typed text asks for, which found files come first, how a place is
// shown, walking through folders, the collection of several files, and an app's last files.

/// What the typed text asks of the files.
public enum FileQuery: Equatable {
    /// A space first, then part of a name: " tax".
    case name(String)
    /// "in " and words: files with those words inside.
    case inside(String)
    /// "~" or "/" first: a walk through folders. `folder` ends with "/"; `rest` narrows what is in it.
    case path(folder: String, rest: String)

    public static func parse(_ typed: String) -> FileQuery? {
        if typed.hasPrefix(" ") { return .name(typed.trimmingCharacters(in: .whitespaces)) }
        if typed.lowercased().hasPrefix("in ") { return .inside(String(typed.dropFirst(3)).trimmingCharacters(in: .whitespaces)) }
        if typed == "~" { return .path(folder: "~/", rest: "") }
        guard typed.hasPrefix("~/") || typed.hasPrefix("/") else { return nil }
        guard let slash = typed.lastIndex(of: "/") else { return nil }
        return .path(folder: String(typed[...slash]), rest: String(typed[typed.index(after: slash)...]))
    }

    /// The words to look for, split at spaces.
    public static func words(_ text: String) -> [String] {
        text.split(separator: " ").map(String.init)
    }
}

/// One file or folder that was found.
public struct FileHit: Equatable, Identifiable {
    public var path: String
    public var isFolder: Bool
    /// When it was last opened (or, if the Mac does not know, last changed).
    public var lastUsed: Date?
    public var id: String { path }
    public var name: String { (path as NSString).lastPathComponent }

    public init(path: String, isFolder: Bool = false, lastUsed: Date? = nil) {
        self.path = path; self.isFolder = isFolder; self.lastUsed = lastUsed
    }
}

public enum FilePlace {
    /// "/Users/sam/Documents/Taxes" → "~/Documents/Taxes".
    public static func short(_ path: String, home: String) -> String {
        if path == home { return "~" }
        return path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    /// The folder a file sits in, in short form.
    public static func folder(of path: String, home: String) -> String {
        short((path as NSString).deletingLastPathComponent, home: home)
    }

    /// iCloud Drive's long real place reads as "iCloud Drive".
    public static func friendly(_ shortPath: String) -> String {
        shortPath.replacingOccurrences(of: "~/Library/Mobile Documents/com~apple~CloudDocs", with: "iCloud Drive")
    }

    /// Never shown: hidden things, the Mac's own Library (but iCloud Drive and other cloud folders are shown),
    /// what is inside an app, and build folders.
    public static func isNoise(_ path: String) -> Bool {
        let parts = path.split(separator: "/")
        if parts.contains(where: { $0.hasPrefix(".") }) { return true }
        if parts.dropLast().contains(where: { $0.hasSuffix(".app") || $0.hasSuffix(".photoslibrary") || $0.hasSuffix(".xcodeproj") }) { return true }
        if parts.contains(where: { $0 == "node_modules" || $0 == "DerivedData" }) { return true }
        if let i = parts.firstIndex(of: "Library") {
            let next = parts.indices.contains(i + 1) ? parts[i + 1] : ""
            if next != "Mobile Documents" && next != "CloudStorage" { return true }
        }
        return false
    }
}

public enum FileRanking {
    /// How well a file's name fits the words. 0 = one of the words is not in the name.
    public static func fit(_ words: [String], name: String) -> Double {
        guard !words.isEmpty else { return 0 }
        let n = Match.plain(name)
        guard words.allSatisfy({ n.contains(Match.plain($0)) }) else { return 0 }
        let stem = (name as NSString).deletingPathExtension
        let whole = words.joined(separator: " ")
        return max(40, Match.score(whole, in: stem), Match.score(whole, in: name))
    }

    /// Lately opened files come first among equally good names.
    public static func recency(_ lastUsed: Date?, now: Date) -> Double {
        guard let lastUsed else { return 0 }
        let days = now.timeIntervalSince(lastUsed) / 86_400
        if days < 1 { return 20 }
        if days < 7 { return 14 }
        if days < 30 { return 8 }
        if days < 365 { return 3 }
        return 0
    }

    /// The best files for a name search: name fit plus recency; noise left out.
    public static func byName(_ hits: [FileHit], words: [String], now: Date = Date(), limit: Int = 40) -> [FileHit] {
        var scored: [(hit: FileHit, worth: Double)] = []
        for h in hits where !FilePlace.isNoise(h.path) {
            let f = fit(words, name: h.name)
            if f > 0 { scored.append((h, f + recency(h.lastUsed, now: now))) }
        }
        scored.sort { a, b in
            if a.worth != b.worth { return a.worth > b.worth }
            let (x, y) = (a.hit.lastUsed ?? .distantPast, b.hit.lastUsed ?? .distantPast)
            if x != y { return x > y }
            return a.hit.path < b.hit.path
        }
        return scored.prefix(limit).map(\.hit)
    }

    /// Files found by the words inside them: last opened first.
    public static func byUse(_ hits: [FileHit], limit: Int = 40) -> [FileHit] {
        let clean = hits.filter { !FilePlace.isNoise($0.path) }
        return Array(clean.sorted { a, b in
            let (x, y) = (a.lastUsed ?? .distantPast, b.lastUsed ?? .distantPast)
            if x != y { return x > y }
            return a.path < b.path
        }.prefix(limit))
    }

    /// What is in a folder, narrowed by what was typed after the last "/": names that start with it first,
    /// then names that hold it; folders and files by name. Hidden things only when a "." was typed first.
    public static func inFolder(_ entries: [FileHit], rest: String, limit: Int = 40) -> [FileHit] {
        let q = Match.plain(rest)
        let shown = entries.filter { rest.hasPrefix(".") || !$0.name.hasPrefix(".") }
        func byName(_ a: FileHit, _ b: FileHit) -> Bool { a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending }
        if q.isEmpty { return Array(shown.sorted(by: byName).prefix(limit)) }
        let starts = shown.filter { Match.plain($0.name).hasPrefix(q) }.sorted(by: byName)
        let holds = shown.filter { !Match.plain($0.name).hasPrefix(q) && Match.plain($0.name).contains(q) }.sorted(by: byName)
        return Array((starts + holds).prefix(limit))
    }
}

/// Several files collected in the bar, to do one thing with all of them.
public struct FileCollection: Equatable {
    public private(set) var paths: [String] = []
    public init() {}

    public var isEmpty: Bool { paths.isEmpty }
    public var count: Int { paths.count }

    /// Adds a file; a file that is in already is taken out again. True = it is in now.
    @discardableResult
    public mutating func toggle(_ path: String) -> Bool {
        if let i = paths.firstIndex(of: path) { paths.remove(at: i); return false }
        paths.append(path)
        return true
    }

    public mutating func empty() { paths = [] }

    /// "2 collected: a.pdf, b.pdf" (at most three names, then "…").
    public var summary: String {
        let names = paths.prefix(3).map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
        return "\(count) collected: \(names)\(count > 3 ? ", …" : "")"
    }

    public enum Action: String, CaseIterable {
        case open, show, copyFiles, copyPaths, empty

        public func title(_ n: Int) -> String {
            switch self {
            case .open: return n == 1 ? "Open it" : "Open all \(n)"
            case .show: return n == 1 ? "Show it in Finder" : "Show all \(n) in Finder"
            case .copyFiles: return n == 1 ? "Copy the file" : "Copy the \(n) files"
            case .copyPaths: return n == 1 ? "Copy the path" : "Copy the \(n) paths"
            case .empty: return "Empty the collection"
            }
        }
        public var detail: String {
            switch self {
            case .open: return "Each in its own app"
            case .show: return "Finder marks them"
            case .copyFiles: return "Paste them into Finder or a mail"
            case .copyPaths: return "One path per line"
            case .empty: return "The files themselves stay where they are"
            }
        }
        public var symbol: String {
            switch self {
            case .open: return "arrow.up.forward.app"
            case .show: return "folder"
            case .copyFiles: return "doc.on.doc"
            case .copyPaths: return "text.alignleft"
            case .empty: return "tray"
            }
        }
    }
}

/// The Mac's own list of an app's last files (one small archive per app in the user's Library).
public enum RecentFiles {
    /// The folder with the lists, inside the user's Library folder.
    public static let folder = "Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments"

    /// The list's file for an app: "<bundle id, lower case>.sfl4" (or the older .sfl3 / .sfl2).
    public static func listNames(bundleID: String) -> [String] {
        ["sfl4", "sfl3", "sfl2"].map { bundleID.lowercased() + "." + $0 }
    }

    /// The bookmarks in a list, newest first (the order the Mac keeps).
    public static func bookmarks(inList data: Data) -> [Data] {
        let kinds: [AnyClass] = [NSDictionary.self, NSArray.self, NSData.self, NSString.self, NSNumber.self, NSUUID.self, NSDate.self]
        guard let top = try? NSKeyedUnarchiver.unarchivedObject(ofClasses: kinds, from: data) as? NSDictionary,
              let items = top["items"] as? [NSDictionary] else { return [] }
        return items.compactMap { $0["Bookmark"] as? Data }
    }

    /// The files of a list that still exist, newest first.
    public static func paths(inList data: Data) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for mark in bookmarks(inList: data) {
            var stale = false
            guard let url = try? URL(resolvingBookmarkData: mark, options: [.withoutUI, .withoutMounting], relativeTo: nil,
                                     bookmarkDataIsStale: &stale) else { continue }
            let path = url.path
            if FileManager.default.fileExists(atPath: path), seen.insert(path).inserted { out.append(path) }
        }
        return out
    }
}
