import Foundation
import CoreWLAN
import LaunchCore

/// 0.17: what the Mac was connected to when a speed test ended, and the file in iCloud.
enum SpeedLogging {
    struct Sim { var plan = ""; var startDay = ""; var bars: Int? }

    /// AMS SimCard Menu's own notes (read only, never changed). Nil when that app has not been used on this Mac.
    static func modemAddress() -> String? {
        let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/AMS SimCard Menu")
        guard FileManager.default.fileExists(atPath: support.appendingPathComponent("state.json").path) else { return nil }
        return UserDefaults(suiteName: "com.schabbauer.AMSSimCardMenu")?.string(forKey: "modemAddress") ?? "192.168.188.1"
    }

    static func sim() -> Sim {
        let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/AMS SimCard Menu")
        var s = Sim()
        if let d = try? Data(contentsOf: support.appendingPathComponent("state.json")),
           let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let p = o["package"] as? [String: Any] {
            s.plan = p["plan"] as? String ?? ""; s.startDay = p["startDay"] as? String ?? ""
        }
        if let d = try? Data(contentsOf: support.appendingPathComponent("now.json")),
           let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] { s.bars = o["signalBars"] as? Int }
        return s
    }

    /// Reads the network (about 10 seconds) and fills the entry. Run it off the main thread.
    static func describe(_ entry: SpeedLogEntry, demo: Bool) -> SpeedLogEntry {
        var e = entry
        let info = demo ? NetworkInfo(localIP: "192.168.1.23", publicIP: "203.0.113.7", wifi: ["Wi-Fi signal: Good (-58 dBm)"], pingMs: 14, pingReceived: 3, pingSent: 3) : NetworkReader.read()
        e.pingMs = info.pingMs; e.dnsMs = info.dnsMs; e.wifi = info.wifi; e.router = info.router
        e.dnsServer = info.dnsServer; e.localIP = info.localIP; e.publicIP = info.publicIP
        if let w = CWWiFiClient.shared().interface(), w.rssiValue() != 0 { e.signalDbm = w.rssiValue() }
        if e.place.isEmpty { e.place = AppModel.speedPlaces[info.router] ?? "" }
        e.connection = SpeedLog.connection(router: info.router, modemAddress: modemAddress())
        if e.connection.hasPrefix("Mobile") { let s = sim(); e.simPlan = s.plan; e.simStartDay = s.startDay; e.modemSignalBars = s.bars }
        return e
    }

    static var logFile: URL { AppModel.dataFolder.appendingPathComponent("speed-log.json") }

    static func load() -> [SpeedLogEntry]? {
        guard let d = try? Data(contentsOf: logFile) else { return nil }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return try? dec.decode([SpeedLogEntry].self, from: d)
    }

    static func save(_ log: [SpeedLogEntry]) {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let d = try? enc.encode(log) else { return }
        try? FileManager.default.createDirectory(at: AppModel.dataFolder, withIntermediateDirectories: true)
        try? d.write(to: logFile, options: .atomic)
    }

    static let exportName = "speed-history.csv"

    /// Writes the whole log as one file in the iCloud folder. Returns the file, or nil with a plain reason.
    static func export(_ log: [SpeedLogEntry]) -> (url: URL?, problem: String?) {
        guard let folder = CloudSync.folder else { return (nil, "No iCloud folder in this copy of the app.") }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(exportName)
            try SpeedLog.csv(log).write(to: url, atomically: true, encoding: .utf8)
            return (url, nil)
        } catch {
            return (nil, "The Mac would not write the file (\(error.localizedDescription)). Check that Launch Mate may use Documents.")
        }
    }
}
