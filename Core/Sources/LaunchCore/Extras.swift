import Foundation

// What 0.2 adds to the bar: web addresses, web searches, ready-made Mac actions (CleanShot, System Settings
// pages, day and night, speed test, new snippet from marked text), battery levels, and the Alfred warning.

// MARK: A web address typed in the bar

public enum WebAddress {
    /// "example.com", "www.x.se/page", "https://…" → the address to open (https:// added). nil = not an address.
    public static func url(from typed: String) -> String? {
        let t = typed.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !t.contains(" ") else { return nil }
        let lower = t.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            return t.count > lower.prefix(while: { $0 != ":" }).count + 3 ? t : nil
        }
        // The host: up to the first "/", "?" or "#"; an optional ":port".
        let host = lower.prefix { $0 != "/" && $0 != "?" && $0 != "#" }.split(separator: ":").first.map(String.init) ?? ""
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 2, !parts.contains(where: \.isEmpty) else { return nil }
        // Every part letters, digits or "-"; the ending 2+ letters (so "3.5" and "1.2.3" stay sums).
        guard parts.allSatisfy({ $0.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" } }),
              let end = parts.last, end.count >= 2, end.allSatisfy(\.isLetter) else { return nil }
        // A file name is not an address: "notes.txt", "photo.jpg".
        if parts.count == 2, ["txt", "md", "pdf", "jpg", "jpeg", "png", "doc", "docx", "xls", "xlsx", "zip", "app", "swift", "json"].contains(String(end)) {
            return nil
        }
        return "https://" + t
    }
}

// MARK: Web searches ("g cats")

public struct WebSearch: Codable, Identifiable, Equatable {
    public var id: String
    public var name: String
    /// Typed first, then a space and the words ("g").
    public var keyword: String
    /// The address with {query} where the words go.
    public var address: String
    /// Spoken when the search opens (0.24). Empty = silent.
    public var say: String = ""
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, name: String, keyword: String, address: String, removedAt: Date? = nil, changedAt: Date? = nil) {
        self.id = id; self.name = name; self.keyword = keyword; self.address = address; self.removedAt = removedAt
        self.changedAt = changedAt
    }

    enum CodingKeys: String, CodingKey { case id, name, keyword, address, say, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.get(.name, "")
        keyword = try c.get(.keyword, "")
        address = try c.get(.address, "")
        say = try c.get(.say, "")
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }

    /// The five a new file (or a file from 0.1) starts with.
    public static let starters: [WebSearch] = [
        WebSearch(id: "search-google", name: "Google", keyword: "g", address: "https://www.google.com/search?q={query}"),
        WebSearch(id: "search-youtube", name: "YouTube", keyword: "yt", address: "https://www.youtube.com/results?search_query={query}"),
        WebSearch(id: "search-wikipedia", name: "Wikipedia", keyword: "w", address: "https://en.wikipedia.org/w/index.php?search={query}"),
        WebSearch(id: "search-maps", name: "Apple Maps", keyword: "m", address: "https://maps.apple.com/?q={query}"),
        WebSearch(id: "search-duckduckgo", name: "DuckDuckGo", keyword: "d", address: "https://duckduckgo.com/?q={query}"),
    ]

    /// The address for some words (made safe for an address). nil = the address is broken.
    public func url(for words: String) -> String? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?#/")
        guard let q = words.trimmingCharacters(in: .whitespaces).addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        let full = address.contains("{query}") ? address.replacingOccurrences(of: "{query}", with: q) : address + q
        return URL(string: full) == nil ? nil : full
    }
}

public enum Searches {
    /// "g cats" → (Google, "cats"); "g" alone or "g " → (Google, "") as a hint. nil = no short word fits.
    public static func match(_ typed: String, in searches: [WebSearch]) -> (search: WebSearch, words: String)? {
        let t = typed.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        let first = t.prefix { $0 != " " }
        let rest = t.dropFirst(first.count).trimmingCharacters(in: .whitespaces)
        let key = Match.plain(String(first))
        guard let s = searches.first(where: { $0.removedAt == nil && !$0.keyword.isEmpty && Match.plain($0.keyword) == key }) else { return nil }
        // Only the short word, without a space: a hint only if nothing else is meant (the bar shows it last).
        return (s, rest)
    }
}

// MARK: Ready-made Mac actions

public struct MacAction: Equatable, Identifiable {
    public enum Does: Equatable {
        /// Open a link (cleanshot://…, x-apple.systempreferences:…).
        case open(String)
        case dayNight, speedTest, newSnippetFromMarked, battery, openSettings
        /// AMS Fan Menu: fans at full for this many seconds, then the Mac decides again.
        case fanFull(seconds: Int)
        /// AMS Hand Over Mac (0.20+): open this link (amshandover://capture/…); an older copy only gets opened.
        case handOverCapture(link: String)
        /// AMS Hand Over Mac: open it / bring its window up.
        case handOverOpen
        /// The iPad as a second screen (Sidecar): on = extended screen, off = back to an iPad (0.28).
        case iPadScreen(on: Bool)
        /// 0.29: the iPad shows the same as the Mac screen.
        case iPadMirror
        /// 0.29: the window in front moves to the iPad (the iPad becomes an extended screen first if needed).
        case iPadWindow
        /// 0.29: the iPad sits left (true) or right (false) of the Mac.
        case iPadSide(left: Bool)
    }
    /// "cleanshot.capture-area", "settings.bluetooth", "daynight".
    public let id: String
    public let title: String
    public let detail: String
    public let symbol: String
    /// More words that find it ("screenshot", "dark mode"); never shown.
    public let also: [String]
    public let does: Does
    /// Order inside a set of lines that must keep it (see Candidate.rank); 0 = none.
    public var rank: Int = 0

    public var candidate: Candidate {
        Candidate(id: "action:\(id)", kind: .command, title: title, detail: detail, also: also, rank: rank)
    }

    // CleanShot X's own links (cleanshot.com/docs-api); only offered when CleanShot X is on the Mac.
    public static let cleanShot: [MacAction] = [
        ("capture-area", "Capture area", "camera.viewfinder", ["screenshot", "area"]),
        ("capture-window", "Capture window", "macwindow", ["screenshot", "window"]),
        ("capture-fullscreen", "Capture full screen", "rectangle.dashed", ["screenshot", "full screen"]),
        ("capture-previous-area", "Capture previous area", "arrow.counterclockwise", ["screenshot", "again"]),
        ("scrolling-capture", "Scrolling capture", "arrow.up.and.down.text.horizontal", ["screenshot", "scroll", "long"]),
        ("record-screen", "Record screen", "record.circle", ["record", "video", "screen recording"]),
        ("capture-text", "Read text from the screen", "text.viewfinder", ["ocr", "text", "read"]),
        ("open-history", "History", "clock.arrow.circlepath", ["screenshots", "last"]),
        ("toggle-desktop-icons", "Hide or show desktop icons", "eye.slash", ["desktop", "icons"]),
    ].map { MacAction(id: "cleanshot.\($0.0)", title: "CleanShot: \($0.1)", detail: "CleanShot X",
                      symbol: $0.2, also: $0.3, does: .open("cleanshot://\($0.0)")) }

    /// System Settings pages: (title, page id, symbol, more words).
    public static let settingsPages: [MacAction] = [
        ("Wi‑Fi", "com.apple.wifi-settings-extension", "wifi", ["wifi", "wlan", "internet"]),
        ("Bluetooth", "com.apple.BluetoothSettings", "dot.radiowaves.left.and.right", []),
        ("Network", "com.apple.Network-Settings.extension", "network", ["vpn", "ethernet"]),
        ("Displays", "com.apple.Displays-Settings.extension", "display", ["screen", "monitor", "resolution"]),
        ("Sound", "com.apple.Sound-Settings.extension", "speaker.wave.2", ["volume", "audio", "output"]),
        ("Battery", "com.apple.Battery-Settings.extension", "battery.75percent", ["energy", "power"]),
        ("Keyboard", "com.apple.Keyboard-Settings.extension", "keyboard", ["dictation", "text input"]),
        ("Trackpad", "com.apple.Trackpad-Settings.extension", "rectangle.and.hand.point.up.left", []),
        ("Mouse", "com.apple.Mouse-Settings.extension", "computermouse", []),
        ("Notifications", "com.apple.Notifications-Settings.extension", "bell.badge", []),
        ("Focus", "com.apple.Focus-Settings.extension", "moon", ["do not disturb"]),
        ("Privacy & Security", "com.apple.settings.PrivacySecurity.extension", "hand.raised", ["permissions", "accessibility list", "input monitoring"]),
        ("Desktop & Dock", "com.apple.Desktop-Settings.extension", "dock.rectangle", ["dock", "stage manager", "mission control"]),
        ("Appearance", "com.apple.Appearance-Settings.extension", "circle.lefthalf.filled", ["accent colour"]),
        ("Accessibility", "com.apple.Accessibility-Settings.extension", "accessibility", ["zoom", "voiceover"]),
        ("Control Centre", "com.apple.ControlCenter-Settings.extension", "switch.2", ["control center", "menu bar"]),
        ("Wallpaper", "com.apple.Wallpaper-Settings.extension", "photo", ["background"]),
        ("Lock Screen", "com.apple.Lock-Screen-Settings.extension", "lock.display", ["screen saver"]),
        ("Touch ID & Password", "com.apple.Touch-ID-Settings.extension", "touchid", ["fingerprint", "password"]),
        ("Users & Groups", "com.apple.Users-Groups-Settings.extension", "person.2", ["users"]),
        ("Internet Accounts", "com.apple.Internet-Accounts-Settings.extension", "at", ["mail accounts"]),
        ("Printers & Scanners", "com.apple.Print-Scan-Settings.extension", "printer", ["printer"]),
        ("Software Update", "com.apple.Software-Update-Settings.extension", "arrow.triangle.2.circlepath", ["update", "macos"]),
        ("Storage", "com.apple.settings.Storage", "internaldrive", ["disk", "space"]),
        ("General", "com.apple.systempreferences.GeneralSettings", "gearshape", []),
        ("About this Mac", "com.apple.SystemProfiler.AboutExtension", "info.circle", ["about", "serial"]),
        ("Date & Time", "com.apple.Date-Time-Settings.extension", "clock", ["time zone"]),
        ("Language & Region", "com.apple.Localization-Settings.extension", "globe", ["language", "region"]),
        ("Sharing", "com.apple.Sharing-Settings.extension", "square.and.arrow.up", ["remote", "file sharing"]),
        ("AirDrop & Handoff", "com.apple.AirDrop-Handoff-Settings.extension", "airplayaudio", ["airdrop", "handoff"]),
        ("Login Items", "com.apple.LoginItems-Settings.extension", "list.bullet.rectangle", ["startup", "open at login"]),
        ("Time Machine", "com.apple.Time-Machine-Settings.extension", "clock.arrow.circlepath", ["backup"]),
        ("Startup Disk", "com.apple.Startup-Disk-Settings.extension", "externaldrive", []),
        ("Apple Account", "com.apple.systempreferences.AppleIDSettings", "person.crop.circle", ["icloud", "apple id"]),
        ("Siri", "com.apple.Siri-Settings.extension", "mic", ["apple intelligence"]),
        ("Spotlight", "com.apple.Spotlight-Settings.extension", "magnifyingglass", []),
        ("Screen Time", "com.apple.Screen-Time-Settings.extension", "hourglass", []),
        ("Headphones", "com.apple.HeadphoneSettings", "headphones", ["airpods"]),
        ("Wallet & Apple Pay", "com.apple.WalletSettingsExtension", "wallet.pass", ["apple pay"]),
    ].map { title, page, symbol, also in
        MacAction(id: "settings.\(page)", title: title, detail: "System Settings page", symbol: symbol,
                  also: also + ["settings"], does: .open("x-apple.systempreferences:\(page)"))
    }

    public static let dayNight = MacAction(id: "daynight", title: "Switch day and night look",
                                           detail: "The whole Mac: light ↔ dark", symbol: "circle.lefthalf.filled",
                                           also: ["dark mode", "light mode", "night", "day", "dark", "light"], does: .dayNight)
    public static let speedTest = MacAction(id: "speedtest", title: "Internet speed test",
                                            detail: "A window with the numbers and live graphs", symbol: "speedometer",
                                            also: ["speed", "internet", "network quality"], does: .speedTest)
    public static let newSnippet = MacAction(id: "newsnippet", title: "New snippet from marked text",
                                             detail: "The text you marked becomes a snippet", symbol: "text.badge.plus",
                                             also: ["snippet", "marked", "selection"], does: .newSnippetFromMarked)

    public static let fanFull = MacAction(id: "fanfull", title: "Fans full speed for 1 minute",
                                          detail: "AMS Fan Menu · then the Mac decides again", symbol: "fan",
                                          also: ["fan", "fans", "cool", "full", "cooling", "boost", "hot"], does: .fanFull(seconds: 60))

    public static let fanFull10 = MacAction(id: "fanfull10", title: "Fans full speed for 10 minutes",
                                            detail: "AMS Fan Menu · then the Mac decides again", symbol: "fan",
                                            also: ["fan", "fans", "cool", "full", "cooling", "boost", "hot", "long"], does: .fanFull(seconds: 600))

    /// 0.28: the iPad as an extended screen without System Settings (his "ipadext").
    public static let iPadExtend = MacAction(id: "ipadext", title: "iPad as extended screen",
                                             detail: "Sidecar · the iPad near this Mac becomes a second screen", symbol: "ipad.landscape",
                                             also: ["ipadext", "ipad", "sidecar", "extended screen", "second screen", "extend"], does: .iPadScreen(on: true))
    public static let iPadOff = MacAction(id: "ipadoff", title: "iPad screen off",
                                          detail: "Sidecar · the iPad is an iPad again", symbol: "ipad.slash",
                                          also: ["ipadoff", "ipad", "sidecar", "disconnect"], does: .iPadScreen(on: false))

    public static let iPadMirror = MacAction(id: "ipadmirror", title: "iPad shows the Mac screen",
                                             detail: "Sidecar · the same picture on both, e.g. to show someone", symbol: "rectangle.on.rectangle",
                                             also: ["ipadmirror", "ipad", "sidecar", "mirror", "same screen", "show"], does: .iPadMirror)
    public static let iPadWindow = MacAction(id: "ipadwin", title: "Move this window to the iPad",
                                             detail: "The window you were in goes to the iPad screen", symbol: "macwindow.and.cursorarrow",
                                             also: ["ipadwin", "ipadwindow", "ipad", "sidecar", "window to ipad"], does: .iPadWindow)
    public static let iPadLeft = MacAction(id: "ipadleft", title: "iPad screen left of the Mac",
                                           detail: "The mouse goes to the iPad over the left edge", symbol: "rectangle.lefthalf.inset.filled",
                                           also: ["ipadleft", "ipad", "sidecar", "left"], does: .iPadSide(left: true))
    public static let iPadRight = MacAction(id: "ipadright", title: "iPad screen right of the Mac",
                                            detail: "The mouse goes to the iPad over the right edge", symbol: "rectangle.righthalf.inset.filled",
                                            also: ["ipadright", "ipad", "sidecar", "right"], does: .iPadSide(left: false))

    /// The words that find all six AMS Hand Over Mac lines (0.18). Their order is the rank (1 to 6).
    static let handOverWords = ["capture", "screenshot", "hand over", "handover", "quick mark"]

    private static func handOver(_ id: String, _ title: String, _ detail: String, _ symbol: String, _ does: Does, _ rank: Int) -> MacAction {
        var a = MacAction(id: id, title: title, detail: detail, symbol: symbol, also: handOverWords, does: does)
        a.rank = rank
        return a
    }

    public static let handOverCapture = handOver("handovercapture", "Capture area", "AMS Hand Over Mac · drag over the screen, then mark it",
                                                 "camera.viewfinder", .handOverCapture(link: "amshandover://capture/area"), 1)
    public static let handOverOpen = handOver("handoveropen", "Open AMS Hand Over Mac", "Its window with Settings and How it works",
                                              "tray", .handOverOpen, 2)
    public static let handOverWindow = handOver("handoverwindow", "Capture window", "AMS Hand Over Mac · click a window, then mark it",
                                                "macwindow", .handOverCapture(link: "amshandover://capture/window"), 3)
    public static let handOverFull = handOver("handoverfull", "Capture full screen", "AMS Hand Over Mac · the whole screen, then mark it",
                                              "rectangle.dashed", .handOverCapture(link: "amshandover://capture/full"), 4)
    public static let handOverText = handOver("handovertext", "Text capture", "AMS Hand Over Mac · drag over text, it is read and copied",
                                              "text.viewfinder", .handOverCapture(link: "amshandover://capture/text"), 5)
    public static let handOverRepeat = handOver("handoverrepeat", "Repeat last area", "AMS Hand Over Mac · the same spot again",
                                                "arrow.counterclockwise", .handOverCapture(link: "amshandover://capture/repeat"), 6)

    public static let ownSettings = MacAction(id: "ownsettings", title: "Settings — AMS Launch Mate",
                                              detail: "Snippets, links, keys, guide", symbol: "gearshape",
                                              also: ["settings", "preferences", "launch mate", "setup", "options"], does: .openSettings)

    /// Every action the bar offers; CleanShot's only when it is on the Mac.
    public static func all(cleanShot: Bool) -> [MacAction] {
        [ownSettings, iPadExtend, iPadOff, iPadMirror, iPadWindow, iPadLeft, iPadRight, fanFull, fanFull10, handOverCapture, handOverOpen, handOverWindow, handOverFull, handOverText, handOverRepeat, dayNight, speedTest, newSnippet] + (cleanShot ? Self.cleanShot : []) + settingsPages
    }
}

// MARK: Battery levels

public struct BatteryLevel: Equatable {
    public var device: String
    /// "82 %", or "L 90 % · R 85 % · Case 60 %".
    public var level: String
    /// "Headphones", "Keyboard", "Mouse" … when the Mac says what it is; "" otherwise.
    public var kind: String
    public init(device: String, level: String, kind: String = "") { self.device = device; self.level = level; self.kind = kind }

    /// The device does not tell its level (it is connected, that is all).
    public var hasLevel: Bool { !level.isEmpty }
    /// The line in the bar: "AirPods Pro (Headphones) — L 90 % · R 85 %".
    public var title: String {
        let name = kind.isEmpty || device.localizedCaseInsensitiveContains(kind) ? device : "\(device) (\(kind))"
        return "\(name) — \(hasLevel ? level : "connected, no level reported")"
    }
}

public enum Batteries {
    /// True when the typed text asks for battery levels ("bat", "batt", "battery", "akku", "bluetooth", "devices").
    public static func asked(_ typed: String) -> Bool {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        guard q.count >= 3 else { return false }
        return ["battery", "batteries", "akku", "bluetooth", "devices"].contains { $0.hasPrefix(q) }
    }

    /// `pmset -g batt`: "-InternalBattery-0 (id=…)\t95%; AC attached; …" → the Mac's own level.
    public static func mac(pmset text: String) -> BatteryLevel? {
        guard text.contains("InternalBattery"), let r = text.range(of: #"(\d{1,3})%"#, options: .regularExpression) else { return nil }
        let pct = text[r].dropLast()
        let charging = text.contains("; charging")
        return BatteryLevel(device: "This Mac", level: "\(pct) %" + (charging ? " · charging" : ""))
    }

    /// `ioreg -r -l -k BatteryPercent`: Apple keyboards, mice and trackpads (and some others).
    public static func hid(ioreg text: String) -> [BatteryLevel] {
        var out: [BatteryLevel] = []
        var name: String?
        var pct: String?
        func flush() {
            if let name, let pct, !out.contains(where: { $0.device == name }) { out.append(BatteryLevel(device: name, level: "\(pct) %")) }
            name = nil; pct = nil
        }
        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("+-o") { flush(); continue }
            if let v = value(line, key: "Product") { name = v.trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
            if let v = value(line, key: "BatteryPercent"), Int(v) != nil { pct = v }
        }
        flush()
        return out
    }

    /// Puts the readings together: the Mac first, a reading with a level beats one without, the same device
    /// twice (ioreg + Bluetooth) shows once, devices without a level come last.
    public static func merge(_ lists: [[BatteryLevel]]) -> [BatteryLevel] {
        var out: [BatteryLevel] = []
        for item in lists.joined() {
            if let i = out.firstIndex(where: { $0.device.caseInsensitiveCompare(item.device) == .orderedSame }) {
                if !out[i].hasLevel, item.hasLevel { out[i].level = item.level }
                if out[i].kind.isEmpty { out[i].kind = item.kind }
            } else { out.append(item) }
        }
        return out.filter { $0.device == "This Mac" } + out.filter { $0.device != "This Mac" && $0.hasLevel }
            + out.filter { $0.device != "This Mac" && !$0.hasLevel }
    }

    private static func value(_ line: String, key: String) -> String? {
        let start = "\"\(key)\" = "
        guard line.hasPrefix(start) else { return nil }
        return String(line.dropFirst(start.count)).trimmingCharacters(in: .whitespaces)
    }

    /// `system_profiler SPBluetoothDataType`: connected Bluetooth devices that tell their level (AirPods: left,
    /// right, case; others: "Battery Level").
    public static func bluetooth(profiler text: String) -> [BatteryLevel] {
        var out: [BatteryLevel] = []
        var inConnected = false
        var name: String?
        var parts: [String] = []
        var kind = ""
        func flush() {
            if let name { out.append(BatteryLevel(device: name, level: parts.joined(separator: " · "), kind: kind)) }
            name = nil; parts = []; kind = ""
        }
        for raw in text.split(separator: "\n") {
            let indent = raw.prefix { $0 == " " }.count
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line == "Connected:" { flush(); inConnected = true; continue }
            if line == "Not Connected:" || (indent <= 6 && line.hasSuffix(":")) { flush(); inConnected = false; continue }
            guard inConnected else { continue }
            if line.hasSuffix(":"), !line.contains(": ") { flush(); name = String(line.dropLast()); continue }
            if line.hasPrefix("Minor Type:") { kind = String(line.dropFirst("Minor Type:".count)).trimmingCharacters(in: .whitespaces); continue }
            guard line.contains("Battery Level:"), let r = line.range(of: #"\d{1,3}\s?%"#, options: .regularExpression) else { continue }
            let pct = line[r].replacingOccurrences(of: " ", with: "").dropLast()
            let which: String
            if line.hasPrefix("Left") { which = "L " } else if line.hasPrefix("Right") { which = "R " }
            else if line.hasPrefix("Case") { which = "Case " } else { which = "" }
            parts.append("\(which)\(pct) %")
        }
        flush()
        return out
    }
}

// MARK: Internet speed test

public struct SpeedResult: Equatable {
    public var downMbit: Double
    public var upMbit: Double
    /// "High", "Medium", "Low" or "".
    public var responsiveness: String
    public init(downMbit: Double, upMbit: Double, responsiveness: String) {
        self.downMbit = downMbit; self.upMbit = upMbit; self.responsiveness = responsiveness
    }

    public var lines: [String] {
        var l = ["Download \(Self.number(downMbit)) Mbit/s", "Upload \(Self.number(upMbit)) Mbit/s"]
        if !responsiveness.isEmpty { l.append("Responsiveness: \(responsiveness)") }
        return l
    }
    static func number(_ v: Double) -> String { v >= 100 ? String(Int(v.rounded())) : String(format: "%.1f", v) }

    /// `networkQuality -c` prints JSON: dl_throughput / ul_throughput in bits per second, responsiveness in
    /// round trips per minute (RPM). nil = not a result.
    public static func parse(json data: Data) -> SpeedResult? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dl = (obj["dl_throughput"] as? NSNumber)?.doubleValue,
              let ul = (obj["ul_throughput"] as? NSNumber)?.doubleValue else { return nil }
        var word = ""
        if let rpm = (obj["responsiveness"] as? NSNumber)?.doubleValue ?? (obj["dl_responsiveness"] as? NSNumber)?.doubleValue {
            word = rpm >= 1000 ? "High" : rpm >= 300 ? "Medium" : "Low"
        }
        return SpeedResult(downMbit: dl / 1_000_000, upMbit: ul / 1_000_000, responsiveness: word)
    }
}

// MARK: Network lines: addresses, Wi-Fi, ping (0.14)

public struct NetworkInfo: Equatable {
    public var localIP: String
    public var publicIP: String
    public var wifi: [String]
    public var pingMs: Int?
    public var pingReceived: Int
    public var pingSent: Int
    public var router: String = ""
    public var dnsServer: String = ""
    public var dnsMs: Double?
    public init(localIP: String = "", publicIP: String = "", wifi: [String] = [], pingMs: Int? = nil, pingReceived: Int = 0, pingSent: Int = 0) {
        self.localIP = localIP; self.publicIP = publicIP; self.wifi = wifi
        self.pingMs = pingMs; self.pingReceived = pingReceived; self.pingSent = pingSent
    }

    /// (title, detail) pairs for the bar.
    public var lines: [(title: String, detail: String)] {
        var l: [(String, String)] = []
        for w in wifi { l.append((w, "Wi-Fi")) }
        l.append((localIP.isEmpty ? "This Mac: no local address" : "This Mac: \(localIP)", "Local address"))
        if !router.isEmpty { l.append(("Router: \(router)", "The box the Mac connects to")) }
        if !dnsServer.isEmpty { l.append(("DNS: \(dnsServer)", "Looks up web addresses")) }
        l.append((publicIP.isEmpty ? "Public: not found" : "Public: \(publicIP)", "Address on the internet"))
        if let d = dnsMs { l.append(("DNS answer: \(Int(d.rounded())) ms", SpeedVerdict.dns(d).level.word)) }
        if let ms = pingMs {
            l.append(("Ping: \(ms) ms", SpeedVerdict.ping(Double(ms)).level.word + " · \(pingReceived) of \(pingSent) answered"))
        } else {
            l.append(("Ping: no answer", "Is the internet on?"))
        }
        return l
    }

    /// True when the typed text asks for the network ("ip", "wifi", "ping", "net", "network").
    public static func asked(_ typed: String) -> Bool {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        if q == "ip" { return true }
        guard q.count >= 3 else { return false }
        return ["network", "wifi", "wi-fi", "ping", "address"].contains { $0.hasPrefix(q) }
    }

    /// `system_profiler SPAirPortDataType`: the block "Current Network Information" → signal, speed, channel.
    /// The Mac hides the network's name from apps ("<redacted>"), so the name is not shown.
    public static func wifi(profiler text: String) -> [String] {
        guard text.contains("Status: Connected"), let start = text.range(of: "Current Network Information:") else {
            return text.contains("Wi-Fi:") ? ["Wi-Fi: not connected"] : []
        }
        var block = String(text[start.upperBound...])
        if let end = block.range(of: "Other Local Wi-Fi Networks:") { block = String(block[..<end.lowerBound]) }
        func value(_ key: String) -> String? {
            for raw in block.split(separator: "\n") {
                let line = raw.trimmingCharacters(in: .whitespaces)
                if line.hasPrefix(key + ":") { return line.dropFirst(key.count + 1).trimmingCharacters(in: .whitespaces) }
            }
            return nil
        }
        var out: [String] = []
        if let sn = value("Signal / Noise"), let r = sn.range(of: #"-?\d+"#, options: .regularExpression), let dbm = Int(sn[r]) {
            let word = dbm >= -55 ? "Excellent" : dbm >= -67 ? "Good" : dbm >= -75 ? "Fair" : "Weak"
            out.append("Wi-Fi signal: \(word) (\(dbm) dBm)")
        }
        var parts: [String] = []
        if let phy = value("PHY Mode") { parts.append(phy) }
        if let ch = value("Channel") { parts.append("channel " + ch.replacingOccurrences(of: ", ", with: " · ")) }
        if let rate = value("Transmit Rate") { parts.append("\(rate) Mbit/s") }
        if !parts.isEmpty { out.append("Wi-Fi: " + parts.joined(separator: " · ")) }
        return out.isEmpty ? ["Wi-Fi: connected"] : out
    }

    /// `ping -c N -q`: "3 packets transmitted, 3 packets received" and "round-trip min/avg/max/stddev = a/b/c/d ms".
    public static func ping(output text: String) -> (ms: Int?, received: Int, sent: Int) {
        var sent = 0, received = 0
        if let r = text.range(of: #"(\d+) packets transmitted, (\d+) (packets )?received"#, options: .regularExpression) {
            let nums = text[r].split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
            if nums.count >= 2 { sent = nums[0]; received = nums[1] }
        }
        var ms: Int?
        if let r = text.range(of: #"= [\d.]+/([\d.]+)/"#, options: .regularExpression) {
            let parts = text[r].dropFirst(2).split(separator: "/")
            if parts.count >= 2, let avg = Double(parts[1]) { ms = Int(avg.rounded()) }
        }
        return (ms, received, sent)
    }

    /// An address from the web service: only a plain IPv4 or IPv6 address is accepted.
    public static func cleanAddress(_ text: String) -> String {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let ok = t.range(of: #"^[0-9a-fA-F:.]{3,45}$"#, options: .regularExpression) != nil && (t.contains(".") || t.contains(":"))
        return ok ? t : ""
    }
}

// MARK: Speed window: live numbers (0.15)

public enum LiveSpeed {
    /// Megabit per second from two byte counters (the Mac's counters are 32 bit and wrap around).
    public static func mbit(from old: UInt32, to new: UInt32, seconds: Double) -> Double {
        guard seconds > 0 else { return 0 }
        let delta = new >= old ? UInt64(new - old) : UInt64(UInt32.max - old) + UInt64(new) + 1
        return Double(delta) * 8 / 1_000_000 / seconds
    }

    /// One ping answer: "64 bytes from 1.1.1.1: icmp_seq=0 ttl=57 time=93.1 ms" gives 93.1. nil = no answer.
    public static func pingTime(_ text: String) -> Double? {
        guard let r = text.range(of: #"time=([\d.]+) ms"#, options: .regularExpression) else { return nil }
        return Double(text[r].dropFirst(5).dropLast(3))
    }

    /// The newest samples only (a graph shows the last `limit` seconds).
    public static func trimmed(_ samples: [Double?], limit: Int = 60) -> [Double?] {
        samples.count > limit ? Array(samples.suffix(limit)) : samples
    }
}

// MARK: Plain-words verdicts (0.16): is it good or bad?

public enum VerdictLevel: Int, Comparable, Sendable {
    case bad = 0, soso, good, veryGood
    public static func < (a: VerdictLevel, b: VerdictLevel) -> Bool { a.rawValue < b.rawValue }
    public var word: String {
        switch self { case .veryGood: return "Very good"; case .good: return "Good"; case .soso: return "So-so"; case .bad: return "Bad" }
    }
}

public struct Verdict: Equatable, Sendable {
    public var level: VerdictLevel
    public var words: String
    public var text: String { "\(level.word). \(words)" }
}

/// Ballpark judgements in words anyone understands. Numbers are rough on purpose.
public enum SpeedVerdict {
    public static func ping(_ ms: Double) -> Verdict {
        if ms < 30 { return Verdict(level: .veryGood, words: "Instant. Calls and games feel live.") }
        if ms < 60 { return Verdict(level: .good, words: "Quick. Calls and games are fine.") }
        if ms < 120 { return Verdict(level: .soso, words: "Pages load fine; a video call may lag a little.") }
        if ms < 300 { return Verdict(level: .bad, words: "Slow to react. Video calls and games will lag.") }
        return Verdict(level: .bad, words: "Very slow to react. Video calls will stutter and freeze.")
    }
    public static func download(_ mbit: Double) -> Verdict {
        if mbit >= 100 { return Verdict(level: .veryGood, words: "Plenty. Several HD videos at once, no problem.") }
        if mbit >= 25 { return Verdict(level: .good, words: "Plenty for HD video and big downloads.") }
        if mbit >= 8 { return Verdict(level: .soso, words: "Fine for one video and browsing; big downloads take a while.") }
        if mbit >= 2 { return Verdict(level: .bad, words: "Slow. Video will pause and pages crawl.") }
        return Verdict(level: .bad, words: "Very slow. Almost nothing loads in a good time.")
    }
    public static func upload(_ mbit: Double) -> Verdict {
        if mbit >= 20 { return Verdict(level: .veryGood, words: "Photos, video calls and backups send fast.") }
        if mbit >= 5 { return Verdict(level: .good, words: "Video calls and photos are fine.") }
        if mbit >= 2 { return Verdict(level: .soso, words: "Calls work; photos and videos send slowly.") }
        return Verdict(level: .bad, words: "Calls freeze and photos take forever to send.")
    }
    public static func signal(_ dbm: Int) -> Verdict {
        if dbm >= -55 { return Verdict(level: .veryGood, words: "Strong. You are close to the Wi-Fi box.") }
        if dbm >= -67 { return Verdict(level: .good, words: "Strong enough for everything.") }
        if dbm >= -75 { return Verdict(level: .soso, words: "Okay, but it may drop. Move closer to the Wi-Fi box.") }
        return Verdict(level: .bad, words: "Weak. Move closer to the Wi-Fi box.")
    }
    public static func dns(_ ms: Double) -> Verdict {
        if ms < 30 { return Verdict(level: .veryGood, words: "Web addresses are found at once.") }
        if ms < 80 { return Verdict(level: .good, words: "Web addresses are found quickly.") }
        if ms < 200 { return Verdict(level: .soso, words: "Web pages start a little slowly.") }
        return Verdict(level: .bad, words: "Web addresses are found slowly; pages hang before they start.")
    }

    /// One sentence for the whole picture. `parts` = (name in plain words, level) for what could be measured.
    public static func overall(_ parts: [(name: String, level: VerdictLevel)]) -> String {
        guard !parts.isEmpty else { return "Not enough measured yet." }
        let worst = parts.map(\.level).min() ?? .good
        let weak = parts.filter { $0.level == worst }.map(\.name).joined(separator: ", ")
        switch worst {
        case .veryGood, .good: return "In short: the connection looks fine."
        case .soso: return "In short: it works, but this is weak: \(weak)."
        case .bad: return "In short: there is a problem: \(weak)."
        }
    }
}

// MARK: Router, DNS, DNS time, route trace, history (0.16)

public enum NetworkExtras {
    /// `route -n get default` → "gateway: 192.168.188.1".
    public static func router(route text: String) -> String {
        for raw in text.split(separator: "\n") {
            let l = raw.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("gateway:") { return NetworkInfo.cleanAddress(String(l.dropFirst(8))) }
        }
        return ""
    }
    /// `scutil --dns` → the first "nameserver[0] : …".
    public static func dnsServer(scutil text: String) -> String {
        for raw in text.split(separator: "\n") {
            let l = raw.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("nameserver[0]"), let c = l.firstIndex(of: ":") {
                return NetworkInfo.cleanAddress(String(l[l.index(after: c)...]))
            }
        }
        return ""
    }
    /// `dig` → ";; Query time: 23 msec".
    public static func dnsMs(dig text: String) -> Double? {
        guard let r = text.range(of: #"Query time: (\d+) msec"#, options: .regularExpression) else { return nil }
        return Double(text[r].filter(\.isNumber))
    }
}

public struct TraceHop: Equatable, Sendable {
    public var number: Int
    public var address: String?
    public var ms: Double?

    /// `traceroute -n`: " 1  192.168.188.1  3.456 ms" or " 2  * " (no answer).
    public static func parse(_ text: String) -> [TraceHop] {
        var hops: [TraceHop] = []
        for raw in text.split(separator: "\n") {
            let parts = raw.split(separator: " ", omittingEmptySubsequences: true)
            guard let first = parts.first, let n = Int(first) else { continue }
            let rest = parts.dropFirst().joined(separator: " ")
            let ip = rest.range(of: #"\d{1,3}(\.\d{1,3}){3}"#, options: .regularExpression).map { String(rest[$0]) }
            let ms = rest.range(of: #"[\d.]+ ms"#, options: .regularExpression).flatMap { Double(rest[$0].dropLast(3)) }
            hops.append(TraceHop(number: n, address: ip, ms: ms))
        }
        return hops
    }
}

public struct SpeedRecord: Codable, Equatable, Sendable {
    public var at: Date
    public var downMbit: Double
    public var upMbit: Double
    public init(at: Date, downMbit: Double, upMbit: Double) { self.at = at; self.downMbit = downMbit; self.upMbit = upMbit }
}

public enum SpeedHistory {
    public static let limit = 10
    /// Newest first, at most 10.
    public static func adding(_ record: SpeedRecord, to list: [SpeedRecord]) -> [SpeedRecord] {
        Array(([record] + list).prefix(limit))
    }
}

// MARK: A key of its own (the snippet picker)

public struct HotKey: Codable, Equatable {
    /// The Mac's key code (35 = P) and the modifier keys as Carbon flags (cmd 256, shift 512, option 2048, control 4096).
    public var keyCode: Int
    public var modifiers: Int
    public init(keyCode: Int, modifiers: Int) { self.keyCode = keyCode; self.modifiers = modifiers }

    public static let command = 256, shift = 512, option = 2048, control = 4096
    /// ⌥⌘P, like Alfred's snippet viewer.
    public static let snippetPickerDefault = HotKey(keyCode: 35, modifiers: option | command)

    /// A key needs ⌘, ⌃ or ⌥, so plain typing never sets it off.
    public var isUsable: Bool { modifiers & (Self.command | Self.control | Self.option) != 0 }

    /// "⌥⌘P", in Apple's order: ⌃ ⌥ ⇧ ⌘.
    public func text(letter: String) -> String {
        var s = ""
        if isHyper { return "Hyper " + (letter.count == 1 ? letter.uppercased() : letter) }
        if modifiers & Self.control != 0 { s += "⌃" }
        if modifiers & Self.option != 0 { s += "⌥" }
        if modifiers & Self.shift != 0 { s += "⇧" }
        if modifiers & Self.command != 0 { s += "⌘" }
        return s + (letter.count == 1 ? letter.uppercased() : letter)
    }
}

// MARK: Another app expands the same keyword (Alfred)

/// Right after Launch Mate expands a keyword, deletions it did not make (another app taking the keyword away
/// too) mean two apps expand the same snippets: words vanish.
public struct DoubleExpansion {
    public var window: Double
    public var limit: Int
    private var since: Double?
    private var count = 0

    public init(window: Double = 0.8, limit: Int = 3) { self.window = window; self.limit = limit }

    /// Launch Mate just found a keyword.
    public mutating func expanded(at time: Double) { since = time; count = 0 }

    /// A Delete key that Launch Mate did not press (and not a held key repeating). True = another app is
    /// expanding too (said once per expansion). An app deletes in a burst; a hand cannot press Delete three
    /// times within a quarter of a second.
    public mutating func foreignDelete(at time: Double) -> Bool {
        guard let start = since else { return false }
        guard time - start <= window else { since = nil; return false }
        if let first = burstStart, time - first <= 0.25 { count += 1 } else { burstStart = time; count = 1 }
        if count >= limit { since = nil; burstStart = nil; return true }
        return false
    }
    private var burstStart: Double?

    /// The user typed a letter: their own deletions afterwards are editing, not another app.
    public mutating func typed() { since = nil; burstStart = nil }
}

// MARK: Timer ("timer 3" = a 3 minute timer) (0.5)

public enum TimerAsk {
    /// "timer 3" → 180 seconds; "timer 1.5" → 90; "timer 45s" → 45; "timer 2h" → 7200; "timer 3 min" too.
    /// A bare number means minutes. nil = not a timer ask (or 0, or longer than 24 hours).
    public static func seconds(from typed: String) -> Int? {
        let t = typed.trimmingCharacters(in: .whitespaces).lowercased()
        // 0.19: a number with a unit alone starts a timer too ("10m", "1.5h", "90 sec"); a bare number does not.
        let alone = !t.hasPrefix("timer ")
        var rest = (alone ? Substring(t) : t.dropFirst(6)).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        var unit = 60.0
        var hadUnit = false
        for (word, factor) in [("seconds", 1.0), ("second", 1.0), ("secs", 1.0), ("sec", 1.0), ("s", 1.0),
                               ("hours", 3600.0), ("hour", 3600.0), ("hrs", 3600.0), ("hr", 3600.0), ("h", 3600.0),
                               ("minutes", 60.0), ("minute", 60.0), ("mins", 60.0), ("min", 60.0), ("m", 60.0)]
            .sorted(by: { $0.0.count > $1.0.count }) where rest.hasSuffix(word) {   // longest ending first: "hours" before "s"
            rest = String(rest.dropLast(word.count)).trimmingCharacters(in: .whitespaces)
            unit = factor
            hadUnit = true
            break
        }
        if alone, !hadUnit || rest.range(of: #"^[0-9]+(\.[0-9]+)?$"#, options: .regularExpression) == nil { return nil }
        guard let n = Double(rest), n > 0 else { return nil }
        let s = Int((n * unit).rounded())
        return s >= 1 && s <= 86_400 ? s : nil
    }

    /// "3 minutes", "1 minute 30 seconds", "45 seconds", "2 hours".
    public static func words(_ seconds: Int) -> String {
        func part(_ n: Int, _ w: String) -> String { "\(n) \(w)\(n == 1 ? "" : "s")" }
        let h = seconds / 3600, m = seconds % 3600 / 60, s = seconds % 60
        return [h > 0 ? part(h, "hour") : nil, m > 0 ? part(m, "minute") : nil, s > 0 ? part(s, "second") : nil]
            .compactMap { $0 }.joined(separator: " ")
    }

    /// True while the word "timer" is being typed (to show the running timers).
    public static func asked(_ typed: String) -> Bool {
        let q = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        return q.count >= 3 && "timer".hasPrefix(q)
    }
}

/// 0.20: ⌘, in the bar opens the Settings page that fits the chosen line; nil = the page shown last.
public enum SettingsJump {
    public static func page(forLineID id: String?) -> String? {
        guard let id else { return nil }
        if id.hasPrefix("snippet:") { return "snippets" }
        if id.hasPrefix("link:") { return "links" }
        if id.hasPrefix("search:") || id.hasPrefix("searchhint:") { return "searches" }
        return nil
    }
}

/// 0.37: what ⌘1…⌘9 do in Settings. While the snippet search shows results, the number takes that result line
/// (index 0…8); otherwise it opens that page, as since 0.31. A number past the last result does nothing.
public enum NumberKey {
    public enum Target: Equatable { case page(Int), result(Int), nothing }
    public static func target(number: Int, searching: Bool, resultCount: Int) -> Target {
        guard (1...9).contains(number) else { return .nothing }
        if !searching { return .page(number - 1) }
        return number <= resultCount ? .result(number - 1) : .nothing
    }
}
