import Foundation

/// 0.17: every speed test is kept (no limit), with what the Mac was connected to, and a comment of your own.
public struct SpeedLogEntry: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var at: Date
    public var downMbit: Double
    public var upMbit: Double
    public var responsiveness: String
    public var pingMs: Int?
    public var dnsMs: Double?
    public var signalDbm: Int?
    /// The Wi-Fi lines as the Speed window shows them (signal, standard, channel, rate).
    public var wifi: [String]
    public var router: String
    public var dnsServer: String
    public var localIP: String
    public var publicIP: String
    /// "Mobile modem (SIM card)" when the router is the SIM modem, else "Wi-Fi or other network".
    public var connection: String
    public var simPlan: String
    public var simStartDay: String
    public var modemSignalBars: Int?
    public var comment: String
    /// A name you gave the network (the Wi-Fi name itself is hidden by macOS), e.g. "Hotel".
    public var place: String

    public init(id: String = UUID().uuidString, at: Date, downMbit: Double, upMbit: Double, responsiveness: String = "",
                pingMs: Int? = nil, dnsMs: Double? = nil, signalDbm: Int? = nil, wifi: [String] = [], router: String = "",
                dnsServer: String = "", localIP: String = "", publicIP: String = "", connection: String = "",
                simPlan: String = "", simStartDay: String = "", modemSignalBars: Int? = nil, comment: String = "", place: String = "") {
        self.id = id; self.at = at; self.downMbit = downMbit; self.upMbit = upMbit; self.responsiveness = responsiveness
        self.pingMs = pingMs; self.dnsMs = dnsMs; self.signalDbm = signalDbm; self.wifi = wifi; self.router = router
        self.dnsServer = dnsServer; self.localIP = localIP; self.publicIP = publicIP; self.connection = connection
        self.simPlan = simPlan; self.simStartDay = simStartDay; self.modemSignalBars = modemSignalBars; self.comment = comment; self.place = place
    }

    // Lenient reading: a field a later version adds never makes an older file unreadable.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        at = try c.decode(Date.self, forKey: .at)
        downMbit = try c.decodeIfPresent(Double.self, forKey: .downMbit) ?? 0
        upMbit = try c.decodeIfPresent(Double.self, forKey: .upMbit) ?? 0
        responsiveness = try c.decodeIfPresent(String.self, forKey: .responsiveness) ?? ""
        pingMs = try c.decodeIfPresent(Int.self, forKey: .pingMs)
        dnsMs = try c.decodeIfPresent(Double.self, forKey: .dnsMs)
        signalDbm = try c.decodeIfPresent(Int.self, forKey: .signalDbm)
        wifi = try c.decodeIfPresent([String].self, forKey: .wifi) ?? []
        router = try c.decodeIfPresent(String.self, forKey: .router) ?? ""
        dnsServer = try c.decodeIfPresent(String.self, forKey: .dnsServer) ?? ""
        localIP = try c.decodeIfPresent(String.self, forKey: .localIP) ?? ""
        publicIP = try c.decodeIfPresent(String.self, forKey: .publicIP) ?? ""
        connection = try c.decodeIfPresent(String.self, forKey: .connection) ?? ""
        simPlan = try c.decodeIfPresent(String.self, forKey: .simPlan) ?? ""
        simStartDay = try c.decodeIfPresent(String.self, forKey: .simStartDay) ?? ""
        modemSignalBars = try c.decodeIfPresent(Int.self, forKey: .modemSignalBars)
        comment = try c.decodeIfPresent(String.self, forKey: .comment) ?? ""
        place = try c.decodeIfPresent(String.self, forKey: .place) ?? ""
    }
    private enum Keys: String, CodingKey {
        case id, at, downMbit, upMbit, responsiveness, pingMs, dnsMs, signalDbm, wifi, router, dnsServer, localIP, publicIP
        case connection, simPlan, simStartDay, modemSignalBars, comment, place
    }
}

public enum SpeedLog {
    /// A newly finished test goes first (newest first), nothing is ever dropped.
    public static func adding(_ entry: SpeedLogEntry, to list: [SpeedLogEntry]) -> [SpeedLogEntry] { [entry] + list }

    /// The old last-10 list (0.15–0.16) becomes the first entries of the log; they only have the two speeds.
    public static func migrated(from old: [SpeedRecord]) -> [SpeedLogEntry] {
        old.map { SpeedLogEntry(at: $0.at, downMbit: $0.downMbit, upMbit: $0.upMbit) }
    }

    /// Saves a place for a test, remembers it for its router address, and fills it into earlier tests on that router
    /// that have none. Returns the new log and the remembered map.
    public static func setPlace(_ place: String, for id: String, in log: [SpeedLogEntry], map: [String: String]) -> (log: [SpeedLogEntry], map: [String: String]) {
        var log = log, map = map
        let name = place.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let i = log.firstIndex(where: { $0.id == id }) else { return (log, map) }
        log[i].place = name
        let router = log[i].router
        if !router.isEmpty {
            if name.isEmpty { map[router] = nil } else {
                map[router] = name
                for j in log.indices where log[j].router == router && log[j].place.isEmpty { log[j].place = name }
            }
        }
        return (log, map)
    }

    /// Which connection the Mac used: the SIM modem when the router address is the modem's.
    public static func connection(router: String, modemAddress: String?) -> String {
        if let m = modemAddress, !m.isEmpty, m == router { return "Mobile modem (SIM card)" }
        return "Wi-Fi or other network"
    }

    public static let columns = ["Date", "Time", "Download Mbit/s", "Upload Mbit/s", "Responsiveness", "Ping ms", "DNS answer ms",
                                 "Wi-Fi signal dBm", "Wi-Fi details", "Place", "Connection", "SIM card plan", "SIM card started",
                                 "Modem signal bars (0-5)", "Router", "DNS server", "This Mac", "Public address", "Comment"]

    /// A file Numbers or Excel opens: UTF-8 with a mark, comma between fields, text in quotes when needed.
    /// Oldest first, so a graph in a sheet runs left to right.
    public static func csv(_ log: [SpeedLogEntry], timeZone: TimeZone = .current) -> String {
        let day = DateFormatter(); day.dateFormat = "yyyy-MM-dd"; day.timeZone = timeZone; day.locale = Locale(identifier: "en_US_POSIX")
        let time = DateFormatter(); time.dateFormat = "HH:mm:ss"; time.timeZone = timeZone; time.locale = Locale(identifier: "en_US_POSIX")
        func q(_ s: String) -> String {
            s.contains(where: { ",\"\n\r".contains($0) }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
        }
        var out = "\u{FEFF}" + columns.map(q).joined(separator: ",") + "\n"
        for e in log.sorted(by: { $0.at < $1.at }) {
            let row: [String] = [
                day.string(from: e.at), time.string(from: e.at), String(format: "%.1f", e.downMbit), String(format: "%.1f", e.upMbit),
                e.responsiveness, e.pingMs.map(String.init) ?? "", e.dnsMs.map { String(Int($0.rounded())) } ?? "",
                e.signalDbm.map(String.init) ?? "", e.wifi.joined(separator: " | "), e.place, e.connection, e.simPlan, e.simStartDay,
                e.modemSignalBars.map(String.init) ?? "", e.router, e.dnsServer, e.localIP, e.publicIP, e.comment,
            ]
            out += row.map(q).joined(separator: ",") + "\n"
        }
        return out
    }
}
