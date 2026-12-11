import Foundation
import CoreGraphics

// 0.29: desk setups — one word puts the desk in place (iPad screen, its side, brightness, apps and where their windows go).
// Typed "desk" in the bar lists them; shared through iCloud like snippets and keys.

public struct DeskSetup: Codable, Identifiable, Equatable, SyncRecord {
    public enum IPad: String, Codable, CaseIterable { case leave, extended, mirrored, off
        public var words: String {
            switch self {
            case .leave: return "Leave as it is"
            case .extended: return "Extended screen"
            case .mirrored: return "Shows the Mac screen"
            case .off: return "Off"
            }
        }
    }
    public enum Side: String, Codable, CaseIterable { case leave, left, right
        public var words: String { self == .leave ? "Leave as it is" : self == .left ? "Left of the Mac" : "Right of the Mac" }
    }
    /// 0.30: where an app's window goes on its screen.
    public enum Place: String, Codable, CaseIterable {
        case leave, full, leftHalf, rightHalf, leftThird, rightTwoThirds, remembered
        public var words: String {
            switch self {
            case .leave: return "Where it opens"
            case .full: return "Full screen"
            case .leftHalf: return "Left half"
            case .rightHalf: return "Right half"
            case .leftThird: return "Left third"
            case .rightTwoThirds: return "Right two thirds"
            case .remembered: return "As you placed it"
            }
        }
        public var symbol: String {
            switch self {
            case .leave: return "macwindow"
            case .full: return "rectangle.fill"
            case .leftHalf: return "rectangle.lefthalf.filled"
            case .rightHalf: return "rectangle.righthalf.filled"
            case .leftThird: return "rectangle.leadingthird.inset.filled"
            case .rightTwoThirds: return "rectangle.trailingthird.inset.filled"
            case .remembered: return "pin"
            }
        }
        /// The window's frame inside the screen's usable area (bottom-left origin, like AppKit). nil = leave it.
        /// `remembered` = x, y, width, height as parts (0…1) of that area.
        public func rect(in area: CGRect, remembered: [Double]?) -> CGRect? {
            let x = area.minX, y = area.minY, w = area.width, h = area.height
            switch self {
            case .leave: return nil
            case .full: return area
            case .leftHalf: return CGRect(x: x, y: y, width: w / 2, height: h)
            case .rightHalf: return CGRect(x: x + w / 2, y: y, width: w / 2, height: h)
            case .leftThird: return CGRect(x: x, y: y, width: w / 3, height: h)
            case .rightTwoThirds: return CGRect(x: x + w / 3, y: y, width: w * 2 / 3, height: h)
            case .remembered:
                guard let r = remembered, r.count == 4 else { return nil }
                let f = r.map { max(0, min(1, $0)) }
                return CGRect(x: x + f[0] * w, y: y + f[1] * h, width: max(0.05, f[2]) * w, height: max(0.05, f[3]) * h)
            }
        }
        /// The parts (0…1) of `area` a window frame takes, for "Use how the windows are now".
        public static func parts(of frame: CGRect, in area: CGRect) -> [Double] {
            guard area.width > 0, area.height > 0 else { return [0, 0, 1, 1] }
            let v = [(frame.minX - area.minX) / area.width, (frame.minY - area.minY) / area.height,
                     frame.width / area.width, frame.height / area.height]
            return v.map { (max(0, min(1, Double($0))) * 1000).rounded() / 1000 }
        }
    }
    public struct App: Codable, Equatable, Identifiable {
        public var path: String
        /// true = its windows go to the iPad (only when the iPad is an extended screen).
        public var onIPad: Bool
        /// 0.30: where its window goes on that screen.
        public var place: Place
        /// 0.30: for `.remembered`: x, y, width, height as parts of the screen.
        public var frame: [Double]?
        public var id: String { path }
        public init(path: String, onIPad: Bool = false, place: Place = .leave, frame: [Double]? = nil) {
            self.path = path; self.onIPad = onIPad; self.place = place; self.frame = frame
        }
        enum CodingKeys: String, CodingKey { case path, onIPad, place, frame }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            path = try c.decode(String.self, forKey: .path)
            onIPad = (try? c.decodeIfPresent(Bool.self, forKey: .onIPad)) ?? false
            place = (try? c.decodeIfPresent(Place.self, forKey: .place)) ?? .leave
            frame = try? c.decodeIfPresent([Double].self, forKey: .frame)
        }
        public var name: String { ((path as NSString).lastPathComponent as NSString).deletingPathExtension }
        /// True when the desk must wait for this app's window (it goes to the iPad or to a place).
        public func needsWindow(iPadExtended: Bool) -> Bool { (onIPad && iPadExtended) || place != .leave }
    }

    public var id: String
    public var name: String
    public var iPad: IPad
    public var side: Side
    /// 0...100; nil = leave the brightness alone.
    public var brightness: Int?
    public var apps: [App]
    public var removedAt: Date?
    public var changedAt: Date?

    public init(id: String = UUID().uuidString, name: String, iPad: IPad = .extended, side: Side = .leave,
                brightness: Int? = nil, apps: [App] = []) {
        self.id = id; self.name = name; self.iPad = iPad; self.side = side; self.brightness = brightness; self.apps = apps
    }

    enum CodingKeys: String, CodingKey { case id, name, iPad, side, brightness, apps, removedAt, changedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, UUID().uuidString)
        name = try c.get(.name, "Desk")
        iPad = (try? c.decodeIfPresent(IPad.self, forKey: .iPad)) ?? .leave
        side = (try? c.decodeIfPresent(Side.self, forKey: .side)) ?? .leave
        brightness = try c.decodeIfPresent(Int.self, forKey: .brightness)
        apps = try c.get(.apps, [])
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
        changedAt = try c.decodeIfPresent(Date.self, forKey: .changedAt)
    }

    /// The bar line: "Desk: Work".
    public var title: String { "Desk: \(name)" }

    /// What it will do, short: "iPad extended, right · brightness 60 % · 3 apps (1 on the iPad)".
    public var summary: String {
        var parts: [String] = []
        switch iPad {
        case .leave: break
        case .off: parts.append("iPad off")
        case .mirrored: parts.append("iPad shows the Mac screen")
        case .extended: parts.append(side == .leave ? "iPad extended" : "iPad extended, \(side == .left ? "left" : "right")")
        }
        if let b = brightness { parts.append("brightness \(b) %") }
        if !apps.isEmpty {
            let onPad = iPad == .extended ? apps.filter(\.onIPad).count : 0
            let placed = apps.filter { $0.place != .leave }.count
            var more: [String] = []
            if onPad > 0 { more.append("\(onPad) on the iPad") }
            if placed > 0 { more.append("\(placed) placed") }
            parts.append("\(apps.count) app\(apps.count == 1 ? "" : "s")" + (more.isEmpty ? "" : " (\(more.joined(separator: ", ")))"))
        }
        return parts.isEmpty ? "Does nothing yet — edit it in Settings › Desk setups" : parts.joined(separator: " · ")
    }

    /// The bar line for this setup.
    public var candidate: Candidate {
        Candidate(id: "desk:\(id)", kind: .command, title: title, detail: summary, keyword: "desk")
    }

    /// The line that opens Settings › Desk setups for a new one.
    public static let newLine = Candidate(id: "desk:new", kind: .command, title: "New desk setup", detail: "Settings › Desk setups", keyword: "desk")

    /// An example the page offers when there is none yet.
    public static func starter() -> DeskSetup { DeskSetup(name: "Desk", iPad: .extended, side: .right) }
}

// MARK: Brightness typed in the bar ("bright 40")

public enum BrightnessAsk {
    /// "bright 40", "brightness 40 %", "bri 75" → 40 / 75; out of 0...100 or no number → nil.
    public static func level(from typed: String) -> Int? {
        let words = Match.plain(typed).trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "%", with: " ").split(separator: " ").map(String.init)
        guard words.count == 2, words[0].count >= 3, "brightness".hasPrefix(words[0]),
              let n = Int(words[1]), (0...100).contains(n) else { return nil }
        return n
    }
    /// The word alone: "bri", "bright", "brightness" — the bar shows a hint.
    public static func asked(_ typed: String) -> Bool {
        let w = Match.plain(typed).trimmingCharacters(in: .whitespaces)
        return w.count >= 3 && "brightness".hasPrefix(w)
    }
}
