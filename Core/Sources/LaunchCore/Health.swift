import Foundation

/// Rules for the health log and the "listener keeps stopping" warning (0.10).
public enum HealthRule {
    /// A listener that had to be restarted more than this often within a day is worth a warning.
    public static let limit = 3
    public static let window: TimeInterval = 24 * 3600
    /// The log keeps this many lines; older ones go.
    public static let keepLines = 400

    /// The restart times that are still inside the last day.
    public static func recent(_ restarts: [Double], now: Double) -> [Double] {
        restarts.filter { now - $0 < window && $0 <= now + 60 }
    }

    /// More than three restarts within a day.
    public static func shouldWarn(restarts: [Double], now: Double) -> Bool {
        recent(restarts, now: now).count > limit
    }

    /// "2026-12-03 12:20:05  Two-tap listener restarted"
    public static func line(_ text: String, at date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(format: "%04d-%02d-%02d %02d:%02d:%02d  %@", c.year ?? 0, c.month ?? 0, c.day ?? 0,
                      c.hour ?? 0, c.minute ?? 0, c.second ?? 0, text)
    }

    /// The last `keep` lines of a log.
    public static func trimmed(_ log: String, keep: Int = keepLines) -> String {
        let lines = log.split(separator: "\n", omittingEmptySubsequences: true)
        return lines.suffix(keep).joined(separator: "\n") + (lines.isEmpty ? "" : "\n")
    }
}
