import AppKit
import LaunchCore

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

    private static var shotCache: (at: Date, limit: Int, files: [ReceivedFile])?

    /// 0.21: the newest captures in Pictures › Hand Over history, newest first (read at most every 5 seconds).
    static func shotLines(limit: Int) -> [Candidate] {
        let root = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Pictures").appendingPathComponent(ShotAsk.folderName)
        let files: [ReceivedFile]
        if let c = shotCache, Date().timeIntervalSince(c.at) < 5, c.limit >= limit { files = Array(c.files.prefix(limit)) }
        else {
            files = ReceivedFiles.newest(ReceivedFiles.scan(root, limit: 500)
                .filter { ShotAsk.counts(name: ($0.path as NSString).lastPathComponent) }, limit: limit)
            shotCache = (Date(), limit, files)
        }
        if files.isEmpty { return [Candidate(id: "shot:none", kind: .answer, title: ShotAsk.none)] }
        return files.map {
            Candidate(id: "file:\($0.path)", kind: .file, title: "Screenshot",
                      detail: ReceivedFiles.when($0.date) + " · " + ShotAsk.shown)
        }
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
