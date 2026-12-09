import AppKit
import LaunchCore
import Vision

/// AMS Hand Over Mac as seen from the bar (0.19): is it here, which version, send files to it.
enum HandOverApp {
    static let bundleID = "com.schabbauer.AMSHandOverMac"

    private static var cache: (at: Date, url: URL?, version: String?)?

    private static func read() -> (url: URL?, version: String?) {
        if let c = cache, Date().timeIntervalSince(c.at) < 10 { return (c.url, c.version) }
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        let version = url.flatMap { Bundle(url: $0)?.infoDictionary?["CFBundleShortVersionString"] as? String }
        cache = (Date(), url, version)
        return (url, version)
    }

    static var url: URL? { read().url }
    static var isInstalled: Bool { url != nil }
    static var status: HandOverStatus { let r = read(); return HandOverStatus.of(installedVersion: r.version, installed: r.url != nil) }

    /// Opens the files WITH Hand Over (it sends them to the iPhone), without bringing it to the front.
    @discardableResult
    static func send(_ paths: [String]) -> Bool {
        guard let app = url, !paths.isEmpty else { return false }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.open(paths.map { URL(fileURLWithPath: $0) }, withApplicationAt: app, configuration: config) { _, _ in }
        return true
    }

    static func isFolder(_ path: String) -> Bool {
        var d: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &d) && d.boolValue
    }

    /// Words in amber that stand in for the grey detail of a Hand Over line; nil = as usual.
    static func warning(forActionID id: String) -> String? {
        guard id.hasPrefix("handover") else { return nil }
        return HandOverStatus.warning(status, capture: id != "handoveropen")
    }

    private static var shotCache: (at: Date, files: [ReceivedFile])?
    /// How many pictures of the folder the bar looks at (Hand Over keeps 40; more only if the owner adds some).
    private static let shotScan = 200

    /// The pictures in Pictures › Hand Over history, newest first (read at most every 5 seconds).
    private static func shotFiles() -> [ReceivedFile] {
        if let c = shotCache, Date().timeIntervalSince(c.at) < 5 { return c.files }
        let root = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Pictures").appendingPathComponent(ShotAsk.folderName)
        let files = ReceivedFiles.newest(ReceivedFiles.scan(root, limit: 500)
            .filter { ShotAsk.counts(name: ($0.path as NSString).lastPathComponent) }, limit: shotScan)
        shotCache = (Date(), files)
        ShotText.shared.read(files)   // 0.22: their text is read in the background, ready for "hist mail"
        return files
    }

    /// 0.21: the newest captures in Pictures › Hand Over history, newest first.
    static func shotLines(limit: Int) -> [Candidate] {
        let files = shotFiles().prefix(limit)
        if files.isEmpty { return [Candidate(id: "shot:none", kind: .answer, title: ShotAsk.none)] }
        return files.map {
            Candidate(id: "file:\($0.path)", kind: .file, title: "Screenshot",
                      detail: ReceivedFiles.when($0.date) + " · " + ShotAsk.shown)
        }
    }

    /// 0.22: "hist mail" — only the captures with these words in the picture, newest first.
    /// While pictures are still being read, a last line says how far the reading is.
    static func shotSearchLines(words: [String], limit: Int) -> [Candidate] {
        let files = shotFiles()
        if files.isEmpty { return [Candidate(id: "shot:none", kind: .answer, title: ShotAsk.none)] }
        var lines: [Candidate] = []
        var unread = 0
        for f in files {
            guard let text = ShotText.shared.text(for: f) else { unread += 1; continue }
            guard lines.count < limit - 1, ShotAsk.fits(text: text, words: words) else { continue }
            lines.append(Candidate(id: "file:\(f.path)", kind: .file, title: "Screenshot",
                                   detail: ReceivedFiles.when(f.date) + " · " + ShotAsk.excerpt(text: text, words: words)))
        }
        if unread > 0 {
            lines.append(Candidate(id: "shot:reading", kind: .answer, title: ShotAsk.reading(done: files.count - unread, total: files.count),
                                   detail: "The list fills in by itself"))
        } else if lines.isEmpty {
            lines.append(Candidate(id: "shot:none", kind: .answer, title: ShotAsk.noneWith(words), detail: ShotAsk.shown))
        }
        return lines
    }

    /// ⌘↩ on a history line: Hand Over opens it with its marks still changeable.
    @discardableResult
    static func openShot(_ path: String) -> Bool {
        guard isInstalled, let link = ShotAsk.link(forFile: (path as NSString).lastPathComponent) else { return false }
        NSWorkspace.shared.open(link)
        return true
    }

    private static var receivedCache: (at: Date, limit: Int, files: [ReceivedFile])?

    /// The received files (0.19): the newest in Downloads › Hand Over, as ordinary file lines.
    static func receivedLines(limit: Int) -> [Candidate] {
        let root = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads/Hand Over")
        // Read at most every 5 seconds, not on every key (0.19 review).
        let files: [ReceivedFile]
        if let c = receivedCache, Date().timeIntervalSince(c.at) < 5, c.limit >= limit { files = Array(c.files.prefix(limit)) }
        else { files = ReceivedFiles.scan(root, limit: limit); receivedCache = (Date(), limit, files) }
        if files.isEmpty { return [Candidate(id: "file:none", kind: .file, title: ReceivedFiles.none)] }
        return files.map {
            Candidate(id: "file:\($0.path)", kind: .file, title: ($0.path as NSString).lastPathComponent,
                      detail: ReceivedFiles.when($0.date) + " · " + ReceivedFiles.shown)
        }
    }
}

extension Notification.Name {
    /// A history picture's text was read: the bar asks again while it is open.
    static let shotTextRead = Notification.Name("AMSLaunchMateShotTextRead")
}

/// 0.22: the text in each history picture, read on this Mac (the Mac's own text recognition) and remembered
/// in shot-text.json, so "hist mail" finds a screenshot by what stands in it. Used from the main thread.
final class ShotText {
    static let shared = ShotText()
    private struct Entry: Codable { var date: Double; var text: String }

    private var known: [String: Entry]
    private var busy: Set<String> = []
    private var failed: [String: Int] = [:]
    private let queue = DispatchQueue(label: "com.schabbauer.AMSLaunchMate.shot-text", qos: .utility)
    private static var file: URL { AppModel.dataFolder.appendingPathComponent("shot-text.json") }

    private init() {
        known = (try? Data(contentsOf: Self.file)).flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
    }

    /// nil = not read yet (or the picture changed since).
    func text(for f: ReceivedFile) -> String? {
        guard let e = known[f.path], e.date == f.date.timeIntervalSince1970 else { return nil }
        return e.text
    }

    /// Reads what is new or changed, one picture after the other; forgets pictures that left the folder.
    func read(_ files: [ReceivedFile]) {
        let paths = Set(files.map(\.path))
        let before = known.count
        // An empty look (folder briefly unreadable) forgets nothing.
        if !files.isEmpty { known = known.filter { paths.contains($0.key) } }
        if known.count != before { save() }
        for f in files where text(for: f) == nil && !busy.contains(f.path) {
            busy.insert(f.path)
            queue.async {
                let text = Self.recognise(f.path)
                DispatchQueue.main.async {
                    self.busy.remove(f.path)
                    // nil = the picture could not be opened just now (still being written): try again next time.
                    // After two tries it counts as a picture without text, so "Reading…" always ends.
                    if text == nil { self.failed[f.path, default: 0] += 1 }
                    if let text = text ?? (self.failed[f.path, default: 0] >= 2 ? "" : nil) {
                        self.known[f.path] = Entry(date: f.date.timeIntervalSince1970, text: text)
                        self.failed[f.path] = nil
                    }
                    if self.busy.isEmpty || self.known.count % 5 == 0 { self.save() }
                    NotificationCenter.default.post(name: .shotTextRead, object: nil)
                }
            }
        }
    }

    private func save() {
        guard !AppModel.isDemo, let d = try? JSONEncoder().encode(known) else { return }
        do {
            try FileManager.default.createDirectory(at: AppModel.dataFolder, withIntermediateDirectories: true)
            try d.write(to: Self.file, options: .atomic)
        } catch { NSLog("Launch Mate: could not keep the screenshots' text: \(error)") }
    }

    /// English, Swedish and German, as far as this Mac knows them. "" = a picture without text.
    private static func recognise(_ path: String) -> String? {
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let can = (try? request.supportedRecognitionLanguages()) ?? []
        let wanted = ["en-US", "sv-SE", "de-DE"].filter(can.contains)
        if !wanted.isEmpty { request.recognitionLanguages = wanted }
        do { try VNImageRequestHandler(cgImage: cg).perform([request]) }
        catch { NSLog("Launch Mate: could not read the text in \(path): \(error)"); return "" }
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
