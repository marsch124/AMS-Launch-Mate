import Foundation

public struct Answer: Equatable {
    public let text: String
    public let detail: String
    public init(text: String, detail: String) { self.text = text; self.detail = detail }
}

public enum Calc {
    /// nil when the text is not clearly a sum or a conversion.
    public static func answer(_ query: String, rates: [String: Double] = [:], now: Date = Date(),
                              home: TimeZone = .current, locale: Locale = .current) -> Answer? {
        let words = query.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\u{00A0}" }).map(String.init)
        guard !words.isEmpty, query.count <= 100, words.count <= 30 else { return nil }
        let clean = words.joined(separator: " ")
        let sep = locale.decimalSeparator ?? "."
        if let a = zoneAnswer(words, now: now, home: home, locale: locale) { return a }
        if let a = Dates.answer(words, now: now, home: home) { return a }
        if let a = convertAnswer(words, clean: clean, rates: rates, sep: sep) { return a }
        return sumAnswer(clean, sep: sep)
    }

    // MARK: - Formatting

    static func format(_ v: Double, maxDec: Int, minDec: Int = 0, group: Bool = false, sep: String) -> String {
        var s = String(format: "%.\(maxDec)f", v)
        var neg = false
        if s.hasPrefix("-") { neg = true; s.removeFirst() }
        var parts = s.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        var frac = parts.count > 1 ? parts[1] : ""
        while frac.count > minDec && frac.hasSuffix("0") { frac.removeLast() }
        var intPart = parts[0]
        if group && intPart.count > 3 {
            var out = ""
            for (i, ch) in intPart.reversed().enumerated() {
                if i > 0 && i % 3 == 0 { out.append(" ") }
                out.append(ch)
            }
            intPart = String(out.reversed())
        }
        parts = [intPart]
        var r = intPart + (frac.isEmpty ? "" : sep + frac)
        if neg && (r.contains(where: { $0 != "0" && $0 != "." && $0 != "," && $0 != " " && String($0) != sep })) { r = "-" + r }
        return r
    }

    // MARK: - Number reading

    /// Scans a number (digits, . , and space-grouped thousands) from `chars` at `start`.
    static func scanNumber(_ chars: [Character], from start: Int) -> (String, Int)? {
        var i = start
        var s = ""
        func isD(_ k: Int) -> Bool { k < chars.count && chars[k].isASCII && chars[k].isNumber }
        guard isD(i) || (i < chars.count && (chars[i] == "." || chars[i] == ",") && isD(i + 1)) else { return nil }
        while i < chars.count {
            let c = chars[i]
            if isD(i) { s.append(c); i += 1 }
            else if (c == "." || c == ",") && isD(i + 1) && s.last != nil && s.last!.isNumber { s.append(c); i += 1 }
            else if (c == "." || c == ",") && s.isEmpty && isD(i + 1) { s.append(c); i += 1 }
            else if c == " " && isD(i + 1) && isD(i + 2) && isD(i + 3) && !isD(i + 4)
                        && s.last?.isNumber == true && !s.contains(".") && !s.contains(",") {
                i += 1  // thousands space
            } else { break }
        }
        return s.isEmpty ? nil : (s, i)
    }

    static func normalizeNumber(_ s: String) -> Double? {
        let dots = s.filter { $0 == "." }.count
        let commas = s.filter { $0 == "," }.count
        var t = s
        if dots > 0 && commas > 0 {
            guard let ld = s.lastIndex(of: "."), let lc = s.lastIndex(of: ",") else { return nil }
            let decimal: Character = ld > lc ? "." : ","
            let other: Character = decimal == "." ? "," : "."
            if s.filter({ $0 == decimal }).count != 1 { return nil }
            t = s.filter { $0 != other }
            if decimal == "," { t = t.replacingOccurrences(of: ",", with: ".") }
        } else if commas == 1 {
            t = s.replacingOccurrences(of: ",", with: ".")
        } else if commas > 1 {
            t = s.replacingOccurrences(of: ",", with: "")
        } else if dots > 1 { return nil }
        guard let v = Double(t), v.isFinite else { return nil }
        return v
    }

    // MARK: - Sums

    private enum Tok { case num(Double), op(Character), lp, rp, pct, of }

    private static func tokenize(_ q: String) -> [Tok]? {
        let chars = Array(q)
        var toks: [Tok] = []
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == " " { i += 1; continue }
            if c.isASCII && c.isNumber || ((c == "." || c == ",") && i + 1 < chars.count && chars[i + 1].isNumber) {
                guard let (s, next) = scanNumber(chars, from: i), let v = normalizeNumber(s) else { return nil }
                toks.append(.num(v)); i = next
            } else if "+-*/×÷^".contains(c) { toks.append(.op(c)); i += 1 }
            else if c == "(" { toks.append(.lp); i += 1 }
            else if c == ")" { toks.append(.rp); i += 1 }
            else if c == "%" { toks.append(.pct); i += 1 }
            else if c.isLetter {
                var w = ""
                while i < chars.count && chars[i].isLetter { w.append(chars[i]); i += 1 }
                guard w.lowercased() == "of" else { return nil }
                toks.append(.of)
            } else { return nil }
            if toks.count > 120 { return nil }
        }
        return toks
    }

    private struct Fail: Error {}

    private struct Parser {
        let toks: [Tok]
        var pos = 0
        var depth = 0
        var binaries = 0

        init(_ t: [Tok]) { toks = t }

        func peek() -> Tok? { pos < toks.count ? toks[pos] : nil }

        mutating func expr() throws -> Double {
            depth += 1; defer { depth -= 1 }
            if depth > 40 { throw Fail() }
            var left = try term().0
            while case .op(let o)? = peek(), o == "+" || o == "-" {
                pos += 1; binaries += 1
                let (r, isPct) = try term()
                let right = isPct ? left * r : r
                left = o == "+" ? left + right : left - right
            }
            return left
        }

        mutating func term() throws -> (Double, Bool) {
            var (left, pct) = try unary()
            while case .op(let o)? = peek(), o == "*" || o == "/" || o == "×" || o == "÷" {
                pos += 1; binaries += 1; pct = false
                let (r, _) = try unary()
                if o == "/" || o == "÷" {
                    if r == 0 { throw Fail() }
                    left /= r
                } else { left *= r }
                if !left.isFinite { throw Fail() }
            }
            return (left, pct)
        }

        mutating func unary() throws -> (Double, Bool) {
            depth += 1; defer { depth -= 1 }
            if depth > 40 { throw Fail() }
            if case .op(let o)? = peek(), o == "-" || o == "+" {
                pos += 1
                let (v, _) = try unary()
                return (o == "-" ? -v : v, false)
            }
            return try power()
        }

        mutating func power() throws -> (Double, Bool) {
            let (base, pct) = try postfix()
            if case .op("^")? = peek() {
                pos += 1; binaries += 1
                let (e, _) = try unary()
                let r = pow(base, e)
                if !r.isFinite { throw Fail() }
                return (r, false)
            }
            return (base, pct)
        }

        mutating func postfix() throws -> (Double, Bool) {
            let p = try primary()
            if case .pct? = peek() {
                pos += 1
                if case .of? = peek() {
                    pos += 1; binaries += 1
                    let (x, _) = try unary()
                    return (p / 100 * x, false)
                }
                return (p / 100, true)
            }
            return (p, false)
        }

        mutating func primary() throws -> Double {
            guard let t = peek() else { throw Fail() }
            switch t {
            case .num(let v): pos += 1; return v
            case .lp:
                pos += 1
                let v = try expr()
                guard case .rp? = peek() else { throw Fail() }
                pos += 1
                return v
            default: throw Fail()
            }
        }
    }

    private static func sumAnswer(_ q: String, sep: String) -> Answer? {
        guard let toks = tokenize(q), toks.count >= 2 else { return nil }
        var p = Parser(toks)
        guard let v = try? p.expr(), p.pos == toks.count, p.binaries > 0,
              v.isFinite, abs(v) < 1e15 else { return nil }
        // "5 %" alone counts as a binary only through percent; require a real operation or percent form
        let text = format(v, maxDec: 6, sep: sep)
        return Answer(text: text, detail: q)
    }

    // MARK: - Units and currency

    private struct Unit { let cat: String; let factor: Double; let symbol: String }

    private static let units: [String: Unit] = {
        var t: [String: Unit] = [:]
        func add(_ names: [String], _ cat: String, _ f: Double, _ sym: String) {
            for n in names { t[n] = Unit(cat: cat, factor: f, symbol: sym) }
        }
        add(["mm", "millimeter", "millimetre"], "len", 0.001, "mm")
        add(["cm", "centimeter", "centimetre"], "len", 0.01, "cm")
        add(["m", "meter", "metre"], "len", 1, "m")
        add(["km", "kilometer", "kilometre"], "len", 1000, "km")
        add(["in", "inch", "inche", "\""], "len", 0.0254, "in")
        add(["ft", "foot", "feet", "'"], "len", 0.3048, "ft")
        add(["yd", "yard"], "len", 0.9144, "yd")
        add(["mi", "mile"], "len", 1609.344, "mi")
        add(["g", "gram"], "wt", 1, "g")
        add(["kg", "kilo", "kilogram"], "wt", 1000, "kg")
        add(["lb", "pound"], "wt", 453.59237, "lb")
        add(["oz", "ounce"], "wt", 28.349523125, "oz")
        add(["ml", "milliliter", "millilitre"], "vol", 0.001, "ml")
        add(["cl", "centiliter", "centilitre"], "vol", 0.01, "cl")
        add(["dl", "deciliter", "decilitre"], "vol", 0.1, "dl")
        add(["l", "liter", "litre"], "vol", 1, "l")
        add(["cup"], "vol", 0.2365882365, "cup")
        add(["tbsp", "tablespoon"], "vol", 0.01478676478, "tbsp")
        add(["tsp", "teaspoon"], "vol", 0.00492892159, "tsp")
        add(["gal", "gallon"], "vol", 3.785411784, "gal")
        add(["fl oz", "floz", "fluid ounce"], "vol", 0.0295735295625, "fl oz")
        add(["km/h", "kmh", "kph", "kmph"], "spd", 1 / 3.6, "km/h")
        add(["mph"], "spd", 0.44704, "mph")
        add(["m/s", "mps"], "spd", 1, "m/s")
        add(["knot", "kn", "kt"], "spd", 0.514444, "kn")
        add(["m2", "m²", "sqm"], "area", 1, "m²")
        add(["km2", "km²", "sqkm"], "area", 1_000_000, "km²")
        add(["ha", "hectare"], "area", 10_000, "ha")
        add(["acre"], "area", 4046.8564224, "acre")
        add(["s", "sec", "second"], "time", 1, "s")
        add(["min", "minute"], "time", 60, "min")
        add(["h", "hr", "hour"], "time", 3600, "h")
        add(["d", "day"], "time", 86400, "days")
        add(["week"], "time", 604800, "weeks")
        add(["c", "celsius", "centigrade"], "temp", 1, "°C")
        add(["f", "fahrenheit"], "temp", 2, "°F")
        add(["k", "kelvin"], "temp", 3, "K")
        return t
    }()

    private static func lookupUnit(_ raw: String) -> Unit? {
        var s = raw.lowercased()
            .replacingOccurrences(of: "°", with: "").replacingOccurrences(of: "º", with: "")
            .trimmingCharacters(in: .whitespaces)
        if s.hasSuffix(".") { s.removeLast() }
        if s.isEmpty || s.count > 20 { return nil }
        if s == "inches" || s == "feet" || s == "ft" { return units[s == "inches" ? "in" : s] }
        if let u = units[s] { return u }
        if s.count > 2, s.hasSuffix("es"), let u = units[String(s.dropLast(2))] { return u }
        if s.count > 2, s.hasSuffix("s"), let u = units[String(s.dropLast())] { return u }
        return nil
    }

    private static func toKelvin(_ v: Double, _ code: Double) -> Double {
        code == 1 ? v + 273.15 : (code == 2 ? (v - 32) * 5 / 9 + 273.15 : v)
    }
    private static func fromKelvin(_ k: Double, _ code: Double) -> Double {
        code == 1 ? k - 273.15 : (code == 2 ? (k - 273.15) * 9 / 5 + 32 : k)
    }

    private static let currencyNames: [String: String] = [
        "kr": "SEK", "$": "USD", "€": "EUR", "£": "GBP", "dollar": "USD", "dollars": "USD",
        "euro": "EUR", "euros": "EUR", "krona": "SEK", "kronor": "SEK",
    ]

    private static func currencyCode(_ raw: String) -> String? {
        let s = raw.lowercased().trimmingCharacters(in: .whitespaces)
        if let c = currencyNames[s] { return c }
        if s.count == 3, s.allSatisfy({ $0.isASCII && $0.isLetter }) { return s.uppercased() }
        return nil
    }

    private static func convertAnswer(_ words: [String], clean: String, rates: [String: Double], sep: String) -> Answer? {
        for i in words.indices where i > 0 && i < words.count - 1 {
            let w = words[i].lowercased()
            guard w == "in" || w == "to" else { continue }
            let left = words[..<i].joined(separator: " ")
            let right = words[(i + 1)...].joined(separator: " ")
            if let a = convertPair(left, right, rates: rates, sep: sep, detail: clean) { return a }
        }
        return nil
    }

    private static func convertPair(_ left: String, _ right: String, rates: [String: Double],
                                    sep: String, detail: String) -> Answer? {
        var chars = Array(left)
        var symbolUnit: String? = nil
        if let f = chars.first, "$€£".contains(f) { symbolUnit = String(f); chars.removeFirst() }
        var neg = false
        if chars.first == "-" { neg = true; chars.removeFirst() }
        guard let (numStr, end) = scanNumber(chars, from: 0), var amount = normalizeNumber(numStr) else { return nil }
        if neg { amount = -amount }
        let rest = String(chars[end...]).trimmingCharacters(in: .whitespaces)
        let fromRaw = symbolUnit ?? rest
        if symbolUnit != nil && !rest.isEmpty { return nil }
        guard !fromRaw.isEmpty else { return nil }

        if let from = lookupUnit(fromRaw), let to = lookupUnit(right) {
            guard from.cat == to.cat else { return nil }
            let out: Double
            if from.cat == "temp" {
                out = fromKelvin(toKelvin(amount, from.factor), to.factor)
            } else {
                out = amount * from.factor / to.factor
            }
            guard out.isFinite, abs(out) < 1e15 else { return nil }
            let s = format(out, maxDec: abs(out) >= 1 ? 2 : 4, sep: sep)
            return Answer(text: "\(s) \(to.symbol)", detail: detail)
        }
        if let a = currencyCode(fromRaw), let b = currencyCode(right),
           let ra = rates[a], let rb = rates[b], ra > 0, rb > 0 {
            let out = amount / ra * rb
            guard out.isFinite, abs(out) < 1e15 else { return nil }
            let s = format(out, maxDec: 2, minDec: 2, group: true, sep: sep)
            let na = format(amount, maxDec: 6, sep: sep)
            return Answer(text: "\(s) \(b)", detail: "\(na) \(a) in \(b)")
        }
        return nil
    }

    // MARK: - Time zones

    private static let cities: [String: (String, String)] = {
        let list: [(String, String, [String])] = [
            ("Tokyo", "Asia/Tokyo", []), ("New York", "America/New_York", ["nyc", "newyork"]),
            ("London", "Europe/London", []), ("Paris", "Europe/Paris", []),
            ("Berlin", "Europe/Berlin", []), ("Stockholm", "Europe/Stockholm", []),
            ("Norrköping", "Europe/Stockholm", ["norrkoping"]), ("Oslo", "Europe/Oslo", []),
            ("Copenhagen", "Europe/Copenhagen", []), ("Helsinki", "Europe/Helsinki", []),
            ("Madrid", "Europe/Madrid", []), ("Málaga", "Europe/Madrid", ["malaga"]),
            ("Rome", "Europe/Rome", []), ("Lisbon", "Europe/Lisbon", []),
            ("Amsterdam", "Europe/Amsterdam", []), ("Vienna", "Europe/Vienna", []),
            ("Zurich", "Europe/Zurich", []), ("Athens", "Europe/Athens", []),
            ("Istanbul", "Europe/Istanbul", []), ("Moscow", "Europe/Moscow", []),
            ("Reykjavik", "Atlantic/Reykjavik", []), ("Dubai", "Asia/Dubai", []),
            ("Mumbai", "Asia/Kolkata", ["delhi", "india"]), ("Bangkok", "Asia/Bangkok", []),
            ("Singapore", "Asia/Singapore", []), ("Hong Kong", "Asia/Hong_Kong", []),
            ("Shanghai", "Asia/Shanghai", ["beijing"]), ("Seoul", "Asia/Seoul", []),
            ("Sydney", "Australia/Sydney", []), ("Melbourne", "Australia/Melbourne", []),
            ("Auckland", "Pacific/Auckland", []), ("Los Angeles", "America/Los_Angeles", ["la", "losangeles"]),
            ("San Francisco", "America/Los_Angeles", ["sf"]), ("Chicago", "America/Chicago", []),
            ("Denver", "America/Denver", []), ("Toronto", "America/Toronto", []),
            ("Vancouver", "America/Vancouver", []), ("Mexico City", "America/Mexico_City", []),
            ("São Paulo", "America/Sao_Paulo", ["sao paulo"]), ("Buenos Aires", "America/Argentina/Buenos_Aires", []),
            ("Cairo", "Africa/Cairo", []), ("Johannesburg", "Africa/Johannesburg", []),
            ("Nairobi", "Africa/Nairobi", []), ("Honolulu", "Pacific/Honolulu", []),
            ("UTC", "UTC", []), ("GMT", "GMT", []), ("CET", "CET", []),
            ("EST", "EST", []), ("PST", "America/Los_Angeles", []),
        ]
        var t: [String: (String, String)] = [:]
        for (name, id, aliases) in list {
            t[name.lowercased()] = (name, id)
            for a in aliases { t[a] = (name, id) }
        }
        return t
    }()

    private static func zone(_ raw: String) -> (String, TimeZone)? {
        let key = raw.lowercased().trimmingCharacters(in: .whitespaces)
        guard let (name, id) = cities[key], let tz = TimeZone(identifier: id) ?? TimeZone(abbreviation: id) else { return ZoneNames.find(raw) }
        return (name, tz)
    }

    private static func parseClock(_ raw: String) -> (Int, Int)? {
        let s = raw.lowercased()
        var body = s
        var ampm: String? = nil
        if s.hasSuffix("am") { ampm = "am"; body = String(s.dropLast(2)) }
        else if s.hasSuffix("pm") { ampm = "pm"; body = String(s.dropLast(2)) }
        let parts = body.split(omittingEmptySubsequences: false, whereSeparator: { $0 == ":" || $0 == "." }).map(String.init)
        guard parts.count <= 2, let first = parts.first, first.count <= 2, let h = Int(first) else { return nil }
        var m = 0
        if parts.count == 2 {
            guard parts[1].count == 2, let mm = Int(parts[1]) else { return nil }
            m = mm
        } else if ampm == nil { return nil }
        guard m < 60 else { return nil }
        var hour = h
        if let ap = ampm {
            guard h >= 1 && h <= 12 else { return nil }
            hour = h % 12 + (ap == "pm" ? 12 : 0)
        }
        guard hour < 24 else { return nil }
        return (hour, m)
    }

    private static func zoneAnswer(_ words: [String], now: Date, home: TimeZone, locale: Locale) -> Answer? {
        guard let idx = words.firstIndex(where: { ["in", "to"].contains($0.lowercased()) }),
              idx > 0, idx < words.count - 1 else { return nil }
        guard let (targetName, target) = zone(words[(idx + 1)...].joined(separator: " ")) else { return nil }
        var left = Array(words[..<idx])
        var clock: (Int, Int)? = nil
        let head = left[0].lowercased()
        if head == "time" || head == "now" {
            left.removeFirst()
        } else {
            var headStr = left[0]
            var consumed = 1
            if left.count > 1, ["am", "pm"].contains(left[1].lowercased()) { headStr += left[1]; consumed = 2 }
            guard let c = parseClock(headStr) else { return nil }
            clock = c
            left.removeFirst(consumed)
        }
        var source = home
        var sourceName: String? = nil
        if !left.isEmpty {
            guard let (n, tz) = zone(left.joined(separator: " ")) else { return nil }
            source = tz; sourceName = n
        }
        var when = now
        if let (h, m) = clock {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = source
            guard let d = cal.date(bySettingHour: h, minute: m, second: 0, of: now) else { return nil }
            when = d
        }
        var tcal = Calendar(identifier: .gregorian); tcal.timeZone = target
        var hcal = Calendar(identifier: .gregorian); hcal.timeZone = home
        let tc = tcal.dateComponents([.hour, .minute], from: when)
        var text = String(format: "%02d:%02d %@", tc.hour ?? 0, tc.minute ?? 0, targetName)
        if tcal.dateComponents([.year, .month, .day], from: when) != hcal.dateComponents([.year, .month, .day], from: when) {
            let f = DateFormatter()
            f.locale = locale; f.timeZone = target; f.dateFormat = "EEE"
            text += " (\(f.string(from: when)))"
        }
        let detail: String
        if let (h, m) = clock {
            detail = String(format: "%02d:%02d", h, m) + (sourceName.map { " \($0)" } ?? "") + " in \(targetName)"
        } else {
            detail = "Time in \(targetName)"
        }
        return Answer(text: text, detail: detail)
    }
}
