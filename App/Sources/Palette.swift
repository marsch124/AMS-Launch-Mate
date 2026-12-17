import SwiftUI
import AppKit
import LaunchCore

/// The colours of the app, each pleasing by day and by night. Never teal.
enum Palette {
    private static func dynamic(day: UInt32, night: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? night : day
            return NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }

    /// 0.38: the same colours for AppKit (menu bar digits, menu lines). nil = unknown name.
    static func nsColour(named name: String) -> NSColor? {
        let pairs: [String: (UInt32, UInt32)] = [
            "violet": (0x7A3FD1, 0xB48CFF), "magenta": (0xC2188F, 0xFF6FD0), "blue": (0x1F6FE0, 0x6BB0FF),
            "orange": (0xD9660A, 0xFF9F45), "green": (0x2E8B2E, 0x6FD36F), "amber": (0xA87400, 0xFFC83D)]
        guard let (day, night) = pairs[name] else { return nil }
        return NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? night : day
            return NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
    }

    /// A snippet group's colour by its name in the file (see `GroupColour.names`).
    static func colour(named name: String) -> Color {
        switch name {
        case "violet": return dynamic(day: 0x7A3FD1, night: 0xB48CFF)
        case "magenta": return dynamic(day: 0xC2188F, night: 0xFF6FD0)
        case "blue": return dynamic(day: 0x1F6FE0, night: 0x6BB0FF)
        case "orange": return dynamic(day: 0xD9660A, night: 0xFF9F45)
        case "green": return dynamic(day: 0x2E8B2E, night: 0x6FD36F)
        case "red": return dynamic(day: 0xD12F2F, night: 0xFF7B72)
        case "amber": return dynamic(day: 0xA87400, night: 0xFFC83D)
        case "indigo": return dynamic(day: 0x4B4FD6, night: 0x9A9DFF)
        case "pink": return dynamic(day: 0xD63A72, night: 0xFF8DB4)
        case "brown": return dynamic(day: 0x8A5A2B, night: 0xD0A06A)
        case "coral": return dynamic(day: 0xC8553D, night: 0xFF8A70)
        case "olive": return dynamic(day: 0x6E7A0C, night: 0xC6D45A)
        case "steel": return dynamic(day: 0x3A6A9E, night: 0x93BDEA)
        case "graphite": return dynamic(day: 0x555B66, night: 0xB5BAC4)
        case "sky": return dynamic(day: 0x0B7FC2, night: 0x5CC4FF)
        case "plum": return dynamic(day: 0x9A3D8A, night: 0xE48AD6)   // 0.38: the Timer plans page
        default: return .secondary
        }
    }

    /// In the bar a colour says what kind of thing a line is.
    static func colour(for kind: Candidate.Kind) -> Color {
        switch kind {
        case .app: return colour(named: "violet")
        case .link: return colour(named: "orange")
        case .snippet: return colour(named: "magenta")
        case .command: return colour(named: "indigo")
        case .answer: return colour(named: "blue")
        case .file: return colour(named: "olive")
        }
    }

    /// The page colours of the settings window.
    static let snippets = colour(named: "magenta")
    static let links = colour(named: "orange")
    static let searches = colour(named: "coral")
    static let shortNames = colour(named: "violet")
    static let bar = colour(named: "blue")
    static let alfred = colour(named: "indigo")
    static let permissions = colour(named: "green")
    static let removed = colour(named: "brown")
    static let guide = colour(named: "amber")
    static let news = colour(named: "pink")
    static let files = colour(named: "olive")
    static let cloud = colour(named: "steel")
    static let keys = colour(named: "sky")
    static let desks = colour(named: "red")   // 0.29: desk setups and the iPad
    static let plans = colour(named: "plum")   // 0.38: timer plans
    static let selfCheck = colour(named: "graphite")
}

extension Candidate.Kind {
    /// The word for one line ("App") and for a group heading ("Apps").
    var word: String {
        switch self {
        case .answer: return "Answer"
        case .app: return "App"
        case .link: return "Link"
        case .snippet: return "Snippet"
        case .command: return "Command"
        case .file: return "File"
        }
    }
    var heading: String { self == .answer ? "Answer" : word + "s" }
    /// Apple's symbol for the kind.
    var symbol: String {
        switch self {
        case .answer: return "equal.circle"
        case .app: return "app"
        case .link: return "link"
        case .snippet: return "text.cursor"
        case .command: return "command"
        case .file: return "doc"
        }
    }
}
