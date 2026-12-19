import Foundation

/// Watches what is typed and says when a snippet's keyword has just been finished.
public struct Expander {
    public struct Hit: Equatable {
        public let snippetID: String
        /// How many typed characters to take away before the text goes in.
        public let erase: Int
    }

    private var keywords: [(typed: [Character], id: String)]
    private var buffer: [Character] = []
    private let longest: Int

    /// `keywords`: what is really typed (group prefix + keyword + suffix) and the snippet it stands for.
    public init(keywords: [(typed: String, id: String)]) {
        // Longest first, so "addr2" wins over "addr".
        self.keywords = keywords.filter { !$0.typed.isEmpty }.map { (Array($0.typed), $0.id) }
            .sorted { $0.typed.count > $1.typed.count }
        longest = (self.keywords.first?.typed.count ?? 0) + 1
    }

    /// The keywords from a library: only groups that are on, snippets that expand while typing.
    public init(library: Library) {
        let on = Set(library.activeGroups.filter(\.isOn).map(\.id))
        self.init(keywords: library.activeSnippets.filter { $0.auto && on.contains($0.groupID) }
            .compactMap { s in library.typedKeyword(of: s).map { ($0, s.id) } })
    }

    public var isEmpty: Bool { keywords.isEmpty }

    /// Characters were typed. A hit = the last ones are a keyword.
    public mutating func type(_ text: String) -> Hit? {
        guard !keywords.isEmpty else { return nil }
        buffer.append(contentsOf: text)
        if buffer.count > longest { buffer.removeFirst(buffer.count - longest) }
        for k in keywords where buffer.count >= k.typed.count && Array(buffer.suffix(k.typed.count)) == k.typed {
            // A keyword that starts with a letter or digit only counts at the start of a word,
            // so "addr" does not fire inside "roadaddr". Keywords that start with a sign (!!, ::, ;) fire anywhere.
            if let first = k.typed.first, first.isLetter || first.isNumber, buffer.count > k.typed.count {
                let before = buffer[buffer.count - k.typed.count - 1]
                if before.isLetter || before.isNumber { continue }
            }
            buffer.removeAll()
            return Hit(snippetID: k.id, erase: k.typed.count)
        }
        return nil
    }

    public mutating func backspace() { if !buffer.isEmpty { buffer.removeLast() } }

    /// A click, an arrow key, a ⌘ shortcut, another app: what was typed before no longer counts.
    public mutating func reset() { buffer.removeAll() }
}

/// A snippet's text made ready to type.
public struct Rendered: Equatable {
    public var text: String
    /// {cursor}: how many characters to step back after typing. nil = stay at the end.
    public var cursorBack: Int?
    public init(text: String, cursorBack: Int? = nil) { self.text = text; self.cursorBack = cursorBack }
}

/// {date} {time} {datetime}, with a shift ({date +1d}, {date -2w}, {time +30m}; y M w d h m s) and a form
/// ({date:short|medium|long|full} or a pattern like {date:yyyy-MM-dd}); {clipboard}; {cursor}; {ask:Name}.
public enum Placeholders {
    private static let pattern = try! NSRegularExpression(pattern: #"\{(datetime|date|time|clipboard|cursor|ask)([^{}]*)\}"#)

    private static func tokens(in text: String) -> [(range: Range<String.Index>, name: String, rest: String)] {
        let ns = text as NSString
        return pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            guard let r = Range(m.range, in: text) else { return nil }
            return (r, ns.substring(with: m.range(at: 1)), ns.substring(with: m.range(at: 2)))
        }
    }

    /// The questions of a fill-in snippet, in order, each once: "{ask:Name}" → "Name".
    public static func fields(in text: String) -> [String] {
        var seen: [String] = []
        for t in tokens(in: text) where t.name == "ask" {
            let label = askLabel(t.rest)
            if !label.isEmpty, !seen.contains(label) { seen.append(label) }
        }
        return seen
    }

    private static func askLabel(_ rest: String) -> String {
        (rest.hasPrefix(":") ? String(rest.dropFirst()) : rest).trimmingCharacters(in: .whitespaces)
    }

    public static func render(_ text: String, now: Date = Date(), clipboard: String = "", answers: [String: String] = [:],
                              locale: Locale = .current, calendar: Calendar = .current,
                              timeZone: TimeZone = .current) -> Rendered {
        var out = ""
        var at = text.startIndex
        var cursorAt: Int?
        for t in tokens(in: text) {
            out += text[at..<t.range.lowerBound]
            at = t.range.upperBound
            switch t.name {
            case "clipboard": out += clipboard
            case "cursor": if cursorAt == nil { cursorAt = out.count }
            case "ask": out += answers[askLabel(t.rest)] ?? ""
            default:
                if let words = dateWords(kind: t.name, rest: t.rest, now: now, locale: locale, calendar: calendar, timeZone: timeZone) {
                    out += words
                } else {
                    out += text[t.range]      // not understood: left as it was written
                }
            }
        }
        out += text[at...]
        return Rendered(text: out, cursorBack: cursorAt.flatMap { out.count - $0 > 0 ? out.count - $0 : nil })
    }

    /// " +1d -2w:long" → the shifted date in the asked form. nil = the shift is not understood.
    static func dateWords(kind: String, rest: String, now: Date, locale: Locale, calendar: Calendar, timeZone: TimeZone) -> String? {
        var shiftPart = rest
        var form = ""
        if let colon = rest.firstIndex(of: ":") {
            shiftPart = String(rest[..<colon])
            form = String(rest[rest.index(after: colon)...])
        }
        var cal = calendar
        cal.timeZone = timeZone
        var date = now
        for piece in shiftPart.split(separator: " ") {
            guard let sign = piece.first, sign == "+" || sign == "-", let unit = piece.last,
                  let n = Int(piece.dropFirst().dropLast()) else { return nil }
            let amount = sign == "-" ? -n : n
            let component: Calendar.Component
            switch unit {
            case "y": component = .year
            case "M": component = .month
            case "w": component = .weekOfYear
            case "d": component = .day
            case "h": component = .hour
            case "m": component = .minute
            case "s": component = .second
            default: return nil
            }
            guard let moved = cal.date(byAdding: component, value: amount, to: date) else { return nil }
            date = moved
        }
        let f = DateFormatter()
        f.locale = locale
        f.calendar = cal
        f.timeZone = timeZone
        let styles: [String: DateFormatter.Style] = ["short": .short, "medium": .medium, "long": .long, "full": .full]
        if kind != "time" && (form.isEmpty || styles[form] != nil) {
            // Always 2026-12-15 (his rule, 19 Dec 2026); a pattern like {date:d MMM} still wins.
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = kind == "date" ? "yyyy-MM-dd" : "yyyy-MM-dd HH:mm"
        } else if form.isEmpty || styles[form] != nil {
            let style = styles[form] ?? .medium
            f.dateStyle = kind == "time" ? .none : style
            f.timeStyle = kind == "date" ? .none : (form.isEmpty ? .short : style)
        } else {
            f.dateFormat = form
        }
        return f.string(from: date)
    }
}

/// The Mac types a text in instead of pasting it, so the clipboard is never touched. macOS takes at most
/// 20 UTF-16 letters per typed event, and a line break must be a key of its own (Shift-Return, so a chat
/// app makes a new line instead of sending).
public enum TypingPlan {
    public enum Step: Equatable { case text(String), newLine }
    public static let chunk = 20

    public static func steps(for text: String) -> [Step] {
        var steps: [Step] = []
        var current = ""
        func flush() { if !current.isEmpty { steps.append(.text(current)); current = "" } }
        for character in text {
            if character.isNewline {
                flush()
                steps.append(.newLine)
                continue
            }
            if current.utf16.count + String(character).utf16.count > chunk { flush() }
            current.append(character)
        }
        flush()
        return steps
    }
}
