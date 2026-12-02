import XCTest
@testable import LaunchCore

final class CalcTests: XCTestCase {
    let en = Locale(identifier: "en_US")
    let sv = Locale(identifier: "sv_SE")
    let stockholm = TimeZone(identifier: "Europe/Stockholm")!
    // 2026-12-02 12:00 UTC = 13:00 Wednesday in Stockholm
    var now: Date {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
        return c.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 12))!
    }
    let rates: [String: Double] = ["EUR": 1, "SEK": 11, "USD": 1.25, "GBP": 0.8]

    func a(_ q: String) -> String? {
        Calc.answer(q, rates: rates, now: now, home: stockholm, locale: en)?.text
    }

    func testBasicSum() { XCTAssertEqual(a("2 + 3 * 4"), "14") }
    func testParensAndUnaryMinus() { XCTAssertEqual(a("-(2+3)*2"), "-10"); XCTAssertEqual(a("2^3^2"), "512") }
    func testDecimalComma() { XCTAssertEqual(a("2,5 * 4"), "10"); XCTAssertEqual(a("1,5+1,25"), "2.75") }
    func testThousandsSpaces() { XCTAssertEqual(a("1 000 + 2 500"), "3500") }
    func testPercent() { XCTAssertEqual(a("15% of 240"), "36"); XCTAssertEqual(a("240 + 15%"), "276") }
    func testSymbolsAndRounding() { XCTAssertEqual(a("10 ÷ 3"), "3.333333"); XCTAssertEqual(a("2 × 3"), "6") }
    func testLocaleSeparator() {
        XCTAssertEqual(Calc.answer("5 / 2", locale: sv)?.text, "2,5")
    }
    func testBadInputIsNil() {
        for q in ["1/0", "hello", "42", "1Password", "3d viewer", "(1+2", "2 +", "", "   ", "safari", "1 2", "5%"] {
            XCTAssertNil(a(q), q)
        }
    }
    func testLength() {
        XCTAssertEqual(Calc.answer("10 km in miles", locale: en)?.text, "6.21 mi")
        XCTAssertEqual(Calc.answer("10 km in miles", locale: en)?.detail, "10 km in miles")
        XCTAssertEqual(a("12 in to cm"), "30.48 cm")
    }
    func testWeightVolumeSpeedAreaTime() {
        XCTAssertEqual(a("2 kg to pounds"), "4.41 lb")
        XCTAssertEqual(a("500 ml in cup"), "2.11 cup")
        XCTAssertEqual(a("36 km/h in m/s"), "10 m/s")
        XCTAssertEqual(a("2 ha in m2"), "20000 m²")
        XCTAssertEqual(a("90 min to h"), "1.5 h")
    }
    func testTemperature() {
        XCTAssertEqual(a("100 °C in f"), "212 °F")
        XCTAssertEqual(a("0 c to k"), "273.15 K")
    }
    func testMismatchedUnitsNil() { XCTAssertNil(a("5 kg in km")) }
    func testCurrency() {
        XCTAssertEqual(a("100 eur in sek"), "1 100.00 SEK")
        XCTAssertEqual(Calc.answer("100 eur in sek", rates: rates, locale: en)?.detail, "100 EUR in SEK")
        XCTAssertEqual(a("250 kr to usd"), "28.41 USD")
        XCTAssertEqual(a("$10 in €"), "8.00 EUR")
    }
    func testCurrencyMissingRateNil() { XCTAssertNil(a("100 eur in jpy")) }
    func testTimeNow() { XCTAssertEqual(a("time in tokyo"), "21:00 Tokyo") }
    func testTimeWithClockAndDayChange() {
        XCTAssertEqual(a("15:00 in new york"), "09:00 New York")
        XCTAssertEqual(a("9am stockholm in sydney"), "19:00 Sydney")
        XCTAssertEqual(a("23:00 in tokyo"), "07:00 Tokyo (Thu)")
        XCTAssertEqual(a("12:00 in utc"), "11:00 UTC")
    }
    func testNotAZone() { XCTAssertNil(a("time in narnia")) }
    func testRatesParse() {
        let xml = "<gesmes:Envelope xmlns:gesmes='x' xmlns='y'><Cube><Cube time='2026-12-01'><Cube currency='USD' rate='1.16'/><Cube currency='SEK' rate='10.9'/></Cube></Cube></gesmes:Envelope>"
        let r = Rates.parse(ecbXML: Data(xml.utf8))
        XCTAssertEqual(r["USD"], 1.16); XCTAssertEqual(r["EUR"], 1); XCTAssertEqual(r.count, 3)
        XCTAssertTrue(Rates.parse(ecbXML: Data("<html/>".utf8)).isEmpty)
    }
    func testNeverHangsOnJunk() {
        let junk = String(repeating: "(", count: 90) + "1" + String(repeating: ")", count: 90)
        _ = Calc.answer(junk)
        _ = Calc.answer(String(repeating: "9^", count: 40) + "9")
        XCTAssertNil(Calc.answer(String(repeating: "x", count: 500)))
    }
}
