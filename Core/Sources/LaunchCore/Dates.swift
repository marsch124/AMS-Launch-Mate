import Foundation

/// Week numbers and date sums as answer lines (0.19). Pure: "today" comes in as `now`.
/// Dates read day before month; weeks are ISO weeks (Monday first, week 1 holds the first Thursday).
public enum Dates {
    public static func answer(_ words: [String], now: Date, home: TimeZone) -> Answer? {
        let s = words.joined(separator: " ").lowercased()
        var cal = Calendar(identifier: .iso8601); cal.timeZone = home
        let today = cal.startOfDay(for: now)
        if let a = weekAnswer(s, cal: cal, today: today) { return a }
        if let a = daysAnswer(s, cal: cal, today: today) { return a }
        if let a = sumAnswer(s, cal: cal, today: today) { return a }
        if let p = parseDate(s, cal: cal, today: today, mode: .next) {
            return Answer(text: dateLine(p.date, cal: cal, today: today), detail: s)
        }
        return nil
    }

    // MARK: - Names

    private static let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    private static let monthNames = ["January", "February", "March", "April", "May", "June", "July",
                                     "August", "September", "October", "November", "December"]

    private static let months: [String: Int] = {
        var t: [String: Int] = [:]
        let lists: [[String]] = [
            ["jan", "january", "januari", "januar"], ["feb", "february", "februari", "februar"],
            ["mar", "march", "mars", "marz", "maerz", "märz"], ["apr", "april"], ["may", "maj", "mai"],
            ["jun", "june", "juni"], ["jul", "july", "juli"], ["aug", "august", "augusti"],
            ["sep", "sept", "september"], ["oct", "okt", "october", "oktober"], ["nov", "november"],
            ["dec", "dez", "december", "dezember"],
        ]
        for (i, l) in lists.enumerated() { for n in l { t[n] = i + 1 } }
        return t
    }()

    private static func weekday(_ d: Date, _ cal: Calendar) -> Int { cal.component(.weekday, from: d) - 1 }  // 0 = Sunday
    private static func day(_ d: Date, _ cal: Calendar) -> Int { cal.component(.day, from: d) }
    private static func month(_ d: Date, _ cal: Calendar) -> Int { cal.component(.month, from: d) }
    private static func year(_ d: Date, _ cal: Calendar) -> Int { cal.component(.year, from: d) }

    static func iso(_ d: Date, _ cal: Calendar) -> String { String(format: "%04d-%02d-%02d", year(d, cal), month(d, cal), day(d, cal)) }
    static func long(_ d: Date, _ cal: Calendar) -> String {
        "\(dayNames[weekday(d, cal)]) \(iso(d, cal))"
    }
    static func short(_ d: Date, _ cal: Calendar, withYear: Bool = false) -> String {
        "\(dayNames[weekday(d, cal)].prefix(3)) \(iso(d, cal))"
    }
    private static func count(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }

    private static func daysBetween(_ a: Date, _ b: Date, _ cal: Calendar) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
    }

    static func dateLine(_ d: Date, cal: Calendar, today: Date) -> String {
        let diff = daysBetween(today, d, cal)
        let rel = diff == 0 ? "today" : (diff > 0 ? "in \(count(diff, "day"))" : "\(count(-diff, "day")) ago")
        return "\(long(d, cal)) · week \(cal.component(.weekOfYear, from: d)) · \(rel)"
    }

    // MARK: - Reading a date

    enum Mode { case next, past, onOrAfter(Date) }

    /// Reads one date. Without a year: `.next` = the next such date from today (today counts), `.past` = the latest one up to today,
    /// `.onOrAfter(d)` = the first one from d.
    static func parseDate(_ s: String, cal: Calendar, today: Date, mode: Mode) -> (date: Date, hadYear: Bool)? {
        let t = s.trimmingCharacters(in: .whitespaces)
        switch t {
        case "today", "idag", "heute": return (today, true)
        case "tomorrow", "imorgon", "i morgon": return (cal.date(byAdding: .day, value: 1, to: today)!, true)
        case "yesterday", "igår", "igar", "gestern": return (cal.date(byAdding: .day, value: -1, to: today)!, true)
        default: break
        }
        func ints(_ pattern: String) -> [String]? {
            guard let re = try? NSRegularExpression(pattern: pattern),
                  let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
            return (1..<m.numberOfRanges).map { i in
                let r = m.range(at: i)
                return r.location == NSNotFound ? "" : String(t[Range(r, in: t)!])
            }
        }
        var d = 0, m = 0, y: Int? = nil
        if let g = ints(#"^(\d{4})-(\d{1,2})-(\d{1,2})$"#) { y = Int(g[0]); m = Int(g[1])!; d = Int(g[2])! }
        else if let g = ints(#"^(\d{1,2})\.(\d{1,2})\.(\d{4})$"#) { d = Int(g[0])!; m = Int(g[1])!; y = Int(g[2]) }
        else if let g = ints(#"^(\d{2})/(\d{2})(?:/(\d{4}))?$"#), !g[2].isEmpty || Int(g[0])! > 12 { d = Int(g[0])!; m = Int(g[1])!; y = Int(g[2]) }
        else if let g = ints(#"^(\d{1,2})(?:st|nd|rd|th|\.)? ([a-zäö]+)\.?(?: (\d{4}))?$"#), let mm = months[g[1]] {
            d = Int(g[0])!; m = mm; y = Int(g[2])
        } else if let g = ints(#"^([a-zäö]+)\.? (\d{1,2})(?:st|nd|rd|th)?(?:,? (\d{4}))?$"#), let mm = months[g[0]] {
            d = Int(g[1])!; m = mm; y = Int(g[2])
        } else { return nil }
        guard (1...12).contains(m), (1...31).contains(d) else { return nil }
        func make(_ yy: Int) -> Date? {
            var c = DateComponents(); c.year = yy; c.month = m; c.day = d
            guard let date = cal.date(from: c), cal.component(.day, from: date) == d, cal.component(.month, from: date) == m else { return nil }
            return date
        }
        if let y {
            guard (1900...2200).contains(y), let date = make(y) else { return nil }
            return (date, true)
        }
        let thisYear = cal.component(.year, from: today)
        switch mode {
        case .next, .onOrAfter:
            var from = today
            if case .onOrAfter(let b) = mode { from = b }
            for k in 0...8 { if let date = make(thisYear + k + (from == today ? 0 : cal.component(.year, from: from) - thisYear)), date >= from { return (date, false) } }
        case .past:
            for k in 0...8 { if let date = make(thisYear - k), date <= today { return (date, false) } }
        }
        return nil
    }

    // MARK: - Weeks

    private static func match(_ pattern: String, _ s: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (1..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? "" : String(s[Range(r, in: s)!])
        }
    }

    private static func weekAnswer(_ s: String, cal: Calendar, today: Date) -> Answer? {
        var week: Int
        var yr: Int? = nil
        if ["week", "vecka", "woche"].contains(s) {
            week = cal.component(.weekOfYear, from: today)
            yr = cal.component(.yearForWeekOfYear, from: today)
            let monday = cal.date(byAdding: .day, value: -((weekday(today, cal) + 6) % 7), to: today)!
            return Answer(text: weekLine(week, monday, cal, withYear: false), detail: "This week")
        }
        guard let g = match(#"^(?:week|wk|w|vecka|v|kw|woche)\s?(\d{1,2})(?: (\d{4}))?$"#, s), let w = Int(g[0]), (1...53).contains(w) else { return nil }
        week = w
        yr = Int(g[1]) ?? cal.component(.yearForWeekOfYear, from: today)
        guard let y = yr, (1900...2200).contains(y) else { return nil }
        var c = DateComponents(); c.year = y; c.month = 1; c.day = 4
        guard let jan4 = cal.date(from: c) else { return nil }
        let week1Monday = cal.date(byAdding: .day, value: -((weekday(jan4, cal) + 6) % 7), to: jan4)!
        let monday = cal.date(byAdding: .day, value: 7 * (week - 1), to: week1Monday)!
        let thursday = cal.date(byAdding: .day, value: 3, to: monday)!
        guard cal.component(.yearForWeekOfYear, from: thursday) == y else { return nil }
        return Answer(text: weekLine(week, monday, cal, withYear: true), detail: "Week \(week) of \(y)")
    }

    private static func weekLine(_ week: Int, _ monday: Date, _ cal: Calendar, withYear: Bool) -> String {
        let sunday = cal.date(byAdding: .day, value: 6, to: monday)!
        let crossing = year(monday, cal) != year(sunday, cal)
        return "Week \(week) · \(short(monday, cal, withYear: withYear && crossing)) – \(short(sunday, cal, withYear: withYear))"
    }

    // MARK: - Days between

    private static func daysAnswer(_ s: String, cal: Calendar, today: Date) -> Answer? {
        var from: Date, to: Date
        if let g = match(#"^(?:days|dagar) (?:between|mellan) (.+?) (?:and|och) (.+)$"#, s) {
            guard let a = parseDate(g[0], cal: cal, today: today, mode: .next),
                  let b = parseDate(g[1], cal: cal, today: today, mode: a.hadYear ? .next : .onOrAfter(a.date)) else { return nil }
            from = a.date; to = b.date
        } else if let g = match(#"^(?:days|dagar) (until|to|till|since|sedan) (.+)$"#, s) {
            let since = g[0] == "since" || g[0] == "sedan"
            guard let a = parseDate(g[1], cal: cal, today: today, mode: since ? .past : .next) else { return nil }
            from = since ? a.date : today; to = since ? today : a.date
        } else { return nil }
        if to < from { swap(&from, &to) }
        let n = daysBetween(from, to, cal)
        return Answer(text: count(n, "day"), detail: "\(short(from, cal, withYear: true)) to \(short(to, cal, withYear: true))")
    }

    // MARK: - Date + n units

    private static func sumAnswer(_ s: String, cal: Calendar, today: Date) -> Answer? {
        guard let g = match(#"^(.+?)\s*([+-])\s*(\d{1,6})\s*([a-zåäö]+)$"#, s), let n = Int(g[2]) else { return nil }
        let unit: (Calendar.Component, Int)
        switch g[3] {
        case "d", "day", "days", "dag", "dagar", "tag", "tage": unit = (.day, 1)
        case "w", "wk", "wks", "week", "weeks", "vecka", "veckor", "woche", "wochen": unit = (.day, 7)
        case "m", "mo", "mth", "month", "months", "månad", "manad", "månader", "manader", "monat", "monate": unit = (.month, 1)
        case "y", "yr", "yrs", "year", "years", "år", "ar", "jahr", "jahre": unit = (.year, 1)
        default: return nil
        }
        guard let base = parseDate(g[0], cal: cal, today: today, mode: .next),
              let result = cal.date(byAdding: unit.0, value: (g[1] == "-" ? -1 : 1) * n * unit.1, to: base.date),
              (1900...2200).contains(year(result, cal)) else { return nil }
        return Answer(text: dateLine(result, cal: cal, today: today), detail: "\(short(base.date, cal, withYear: true)) \(g[1]) \(n) \(g[3])")
    }
}
