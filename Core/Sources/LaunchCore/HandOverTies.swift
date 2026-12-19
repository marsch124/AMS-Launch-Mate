import Foundation

// AMS Hand Over Mac and the bar (0.19): its version, what arrived from the iPhone, sending files to it.

/// How AMS Hand Over Mac stands on this Mac.
public enum HandOverStatus: Equatable {
    case notInstalled
    /// Installed, but older than 0.20: it does not know its capture links.
    case old
    case ready

    /// The first version that knows the amshandover://capture/… links.
    public static let capture = "0.20"

    public static func of(installedVersion: String?, installed: Bool) -> HandOverStatus {
        guard installed else { return .notInstalled }
        guard let v = installedVersion, HandOverStatus.version(v, atLeast: capture) else { return .old }
        return .ready
    }

    /// "0.20.1" is at least "0.20"; "0.9" is below "0.20" (numbers, not letters). Missing parts count as 0.
    public static func version(_ v: String, atLeast minimum: String) -> Bool {
        func parts(_ s: String) -> [Int] { s.split(separator: ".").map { Int($0.filter(\.isNumber)) ?? 0 } }
        let a = parts(v), b = parts(minimum)
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return true
    }

    public static let missingWords = "AMS Hand Over Mac is not on this Mac"
    public static let oldWords = "Needs AMS Hand Over Mac 0.20 or newer — opens the app instead"

    /// The amber words that replace a Hand Over line's grey detail; nil = the line is as usual.
    /// `capture`: the line is one of the five capture lines (not "Open AMS Hand Over Mac").
    public static func warning(_ status: HandOverStatus, capture isCapture: Bool) -> String? {
        switch status {
        case .notInstalled: return missingWords
        case .old: return isCapture ? oldWords : nil
        case .ready: return nil
        }
    }
    public static func isWarning(_ detail: String) -> Bool { detail == missingWords || detail == oldWords }
}

/// What the owner types to see what arrived from the iPhone.
public enum ReceivedAsk {
    static let word = "received"
    static let phrases = ["from iphone", "handed over"]

    /// "received", "from iphone", "handed over", or the start of "received" from 3 letters.
    public static func asked(_ typed: String) -> Bool {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        if phrases.contains(q) { return true }
        return q.count >= 3 && word.hasPrefix(q)
    }

    /// The full word or a phrase: the lines come first. A 3-letter start: they stand after better fits.
    public static func isFull(_ typed: String) -> Bool {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        return q == word || phrases.contains(q)
    }

    /// Puts the received lines among the ranked lines. A start such as "rec" lets every line that fits the
    /// typed text at least as well as a 3-letter start of "received" stand first (apps, links …).
    public static func merge(typed: String, ranked: [Candidate], received: [Candidate], uses: Uses, now: Date = Date()) -> [Candidate] {
        if isFull(typed) { return received + ranked }
        let bar = Match.score(typed, in: word)
        let at = ranked.firstIndex { Ranking.worth($0, typed: typed, uses: uses, now: now) < bar } ?? ranked.count
        return Array(ranked[..<at]) + received + Array(ranked[at...])
    }
}

/// 0.21: the screenshot history — what the owner types to see AMS Hand Over Mac's newest captures.
public enum ShotAsk {
    static let word = "history"
    static let phrases = ["screenshots", "screenshot history", "screenshots history"]
    public static let shown = "Pictures › Hand Over history"
    public static let none = "No screenshots yet — AMS Hand Over Mac 0.24 keeps them in Pictures › Hand Over history"
    public static let folderName = "Hand Over history"

    /// "hist" (any start of "history" from 3 letters), "screenshots", "screenshot history".
    public static func asked(_ typed: String) -> Bool {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        if phrases.contains(q) { return true }
        return q.count >= 3 && word.hasPrefix(q)
    }

    public static func isFull(_ typed: String) -> Bool {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        return q == word || phrases.contains(q)
    }

    /// Same rule as the received lines: in full they come first; a start stands after lines that fit better.
    public static func merge(typed: String, ranked: [Candidate], shots: [Candidate], uses: Uses, now: Date = Date()) -> [Candidate] {
        if isFull(typed) { return shots + ranked }
        let bar = Match.score(typed, in: word)
        let at = ranked.firstIndex { Ranking.worth($0, typed: typed, uses: uses, now: now) < bar } ?? ranked.count
        return Array(ranked[..<at]) + shots + Array(ranked[at...])
    }

    /// A file in the history folder (its lines copy the picture on Return).
    public static func isShot(_ path: String) -> Bool {
        let parent = (path as NSString).deletingLastPathComponent
        return (parent as NSString).lastPathComponent == folderName
            && ((parent as NSString).deletingLastPathComponent as NSString).lastPathComponent == "Pictures"
    }

    /// Only pictures count (the hidden index and anything else are left out).
    public static func counts(name: String) -> Bool {
        !name.hasPrefix(".") && ["png", "jpg", "jpeg"].contains((name as NSString).pathExtension.lowercased())
    }

    // MARK: 0.22 — find a screenshot by the text in it ("hist mail")

    public static func noneWith(_ words: [String]) -> String { "No screenshot with \"\(words.joined(separator: " "))\" in it" }
    public static func reading(done: Int, total: Int) -> String { "Reading the screenshots… \(done) of \(total)" }

    /// The words after the history word: "hist mail" → ["mail"]. nil when this is not a search.
    /// The start needs 4 letters of "history" here ("his name" stays an ordinary search).
    public static func search(_ typed: String) -> [String]? {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        if phrases.contains(q) { return nil }
        var rest: Substring?
        for p in phrases.sorted(by: { $0.count > $1.count }) where q.hasPrefix(p + " ") { rest = q.dropFirst(p.count); break }
        if rest == nil, let gap = q.firstIndex(of: " ") {
            let head = String(q[..<gap])
            if (head.count >= 4 && word.hasPrefix(head)) || head == "screenshot" { rest = q[gap...] }
        }
        guard let words = rest?.split(separator: " ").map(String.init), !words.isEmpty else { return nil }
        return words
    }

    /// Every word stands somewhere in the picture's text (capitals and accents do not matter).
    public static func fits(text: String, words: [String]) -> Bool {
        let t = Match.plain(text)
        return !words.isEmpty && words.allSatisfy { t.contains($0) }
    }

    /// The text around the first word found, on one line: "…your order from Mailbox has shipped…".
    public static func excerpt(text: String, words: [String], length: Int = 60) -> String {
        let flat = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let hit = words.lazy.compactMap { flat.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) }.first
        let chars = Array(flat)
        guard chars.count > length else { return flat }
        let at = hit.map { flat.distance(from: flat.startIndex, to: $0.lowerBound) } ?? 0
        let wordLength = hit.map { flat.distance(from: $0.lowerBound, to: $0.upperBound) } ?? 0
        let start = max(0, min(chars.count - length, at - max(0, length - wordLength) / 2))
        let end = min(chars.count, start + length)
        return (start > 0 ? "…" : "") + String(chars[start..<end]).trimmingCharacters(in: .whitespaces) + (end < chars.count ? "…" : "")
    }

    /// The link that makes Hand Over open the picture with its marks: amshandover://history/<file name>.
    public static func link(forFile name: String) -> URL? {
        var c = URLComponents()
        c.scheme = "amshandover"; c.host = "history"; c.path = "/" + name
        return c.url
    }
}

/// A file that arrived from the iPhone.
public struct ReceivedFile: Equatable {
    public let path: String
    public let date: Date
    public init(path: String, date: Date) { self.path = path; self.date = date }
}

public enum ReceivedFiles {
    /// Where they are saved: Downloads › Hand Over, in a folder for each day (yyyy-MM-dd) or directly.
    public static let shown = "Downloads › Hand Over"
    public static let none = "Nothing received from the iPhone yet (Downloads › Hand Over)"

    /// A received file is a file: no folder, nothing hidden (a name starting with a dot).
    public static func counts(name: String, isFolder: Bool) -> Bool { !isFolder && !name.hasPrefix(".") }

    /// Newest first (same time: by name), at most `limit`.
    public static func newest(_ files: [ReceivedFile], limit: Int) -> [ReceivedFile] {
        let sorted = files.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            return ($0.path as NSString).lastPathComponent.localizedCaseInsensitiveCompare(($1.path as NSString).lastPathComponent) == .orderedAscending
        }
        return Array(sorted.prefix(limit))
    }

    /// "Today 14:05", "Yesterday 09:10", "6 Dec 14:05".
    public static func when(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        var cal = calendar
        cal.locale = Locale(identifier: "en_GB")
        let f = DateFormatter()
        f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_GB")
        f.dateFormat = "HH:mm"
        let time = f.string(from: date)
        if cal.isDate(date, inSameDayAs: now) { return "Today " + time }
        if let y = cal.date(byAdding: .day, value: -1, to: now), cal.isDate(date, inSameDayAs: y) { return "Yesterday " + time }
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }

    /// Reads the folder: the files in its day folders and directly in it. A missing folder gives none.
    public static func scan(_ root: URL, limit: Int) -> [ReceivedFile] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .creationDateKey, .contentModificationDateKey]
        var found: [ReceivedFile] = []
        func read(_ folder: URL, deeper: Bool) {
            for url in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? [] {
                let v = try? url.resourceValues(forKeys: Set(keys))
                let isFolder = v?.isDirectory ?? false
                if isFolder {
                    if deeper, !url.lastPathComponent.hasPrefix(".") { read(url, deeper: false) }
                    continue
                }
                guard counts(name: url.lastPathComponent, isFolder: false) else { continue }
                let date = [v?.creationDate, v?.contentModificationDate].compactMap { $0 }.max() ?? .distantPast
                found.append(ReceivedFile(path: url.path, date: date))
            }
        }
        read(root, deeper: true)
        return newest(found, limit: limit)
    }
}

/// The bar's collection, sent to the iPhone: only files; folders are left out.
public enum SendToPhone {
    public static let allID = "collect:sendToPhone"
    public static let symbol = "iphone.and.arrow.forward"
    public static let done = "Sent to the iPhone"

    /// The line after "Copy the 2 paths": nil when there is no file at all.
    public static func line(files: Int, folders: Int) -> (title: String, detail: String)? {
        guard files > 0 else { return nil }
        let title = files == 1 ? "Send it to the iPhone" : "Send all \(files) to the iPhone"
        let detail = folders == 0 ? "Through AMS Hand Over Mac"
            : "\(folders == 1 ? "1 folder is" : "\(folders) folders are") left out"
        return (title, detail)
    }
}

/// 0.19.2: a capture link must reach Hand Over WITHOUT bringing it to the front — bringing an app forward
/// closes the open pop-up menu before the screen is frozen (his report: Hyper A lost the pop-up, ⌃⌥Q kept it).
public enum QuietLink {
    /// True for amshandover://capture/… links (any case); every other link opens as usual.
    public static func staysBehind(_ link: String) -> Bool {
        guard let u = URL(string: link.trimmingCharacters(in: .whitespaces)) else { return false }
        return u.scheme?.lowercased() == "amshandover" && u.host?.lowercased() == "capture"
    }
}
