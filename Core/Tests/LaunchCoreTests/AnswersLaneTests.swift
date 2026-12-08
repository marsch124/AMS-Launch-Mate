import XCTest
@testable import LaunchCore

final class AnswersLaneTests: XCTestCase {
    let en = Locale(identifier: "en_US")
    let stockholm = TimeZone(identifier: "Europe/Stockholm")!
    // Tuesday 8 December 2026, 12:00 in Stockholm
    var now: Date {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
        return c.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 11))!
    }
    func a(_ q: String) -> String? { Calc.answer(q, rates: ["EUR": 1, "SEK": 11], now: now, home: stockholm, locale: en)?.text }

    func testWeeks() {
        XCTAssertEqual(a("week"), "Week 50 · Mon 7 Dec – Sun 13 Dec")
        XCTAssertEqual(a("week 12 2027"), "Week 12 · Mon 22 Mar – Sun 28 Mar 2027")
        XCTAssertEqual(a("vecka 12"), "Week 12 · Mon 16 Mar – Sun 22 Mar 2026")
        XCTAssertEqual(a("w12"), a("v 12"))
        XCTAssertEqual(a("week 1 2027"), "Week 1 · Mon 4 Jan – Sun 10 Jan 2027")
        XCTAssertEqual(a("week 53 2026"), "Week 53 · Mon 28 Dec 2026 – Sun 3 Jan 2027")
        XCTAssertNil(a("week 53 2027"))
    }
    func testDatesAlone() {
        let line = "Thursday 24 December 2026 · week 52 · in 16 days"
        for q in ["24 dec", "24 december 2026", "2026-12-24", "24/12", "24.12.2026", "dec 24"] { XCTAssertEqual(a(q), line, q) }
        XCTAssertEqual(a("8 dec"), "Tuesday 8 December 2026 · week 50 · today")
        XCTAssertEqual(a("1 nov 2026"), "Sunday 1 November 2026 · week 44 · 37 days ago")
        XCTAssertEqual(a("1 nov"), "Monday 1 November 2027 · week 44 · in 328 days")
    }
    func testDaysBetween() {
        XCTAssertEqual(a("days until 24 dec"), "16 days")
        XCTAssertEqual(a("days to 24 dec"), "16 days")
        XCTAssertEqual(a("days since 1 nov"), "37 days")
        XCTAssertEqual(a("days between 1 nov and 24 dec"), "53 days")
        XCTAssertEqual(Calc.answer("days until 24 dec", now: now, home: stockholm, locale: en)?.detail, "Tue 8 Dec 2026 to Thu 24 Dec 2026")
    }
    func testDateSums() {
        XCTAssertEqual(a("24 dec + 10 days"), "Sunday 3 January 2027 · week 53 · in 26 days")
        XCTAssertEqual(a("today + 6 weeks"), "Tuesday 19 January 2027 · week 3 · in 42 days")
        XCTAssertEqual(a("15 mar - 3 months"), "Tuesday 15 December 2026 · week 51 · in 7 days")
        XCTAssertEqual(a("tomorrow + 2 d"), "Friday 11 December 2026 · week 50 · in 3 days")
    }
    func testOldAnswersUnchanged() {
        XCTAssertEqual(a("3.5 + 2"), "5.5")
        XCTAssertEqual(a("10/2"), "5")
        XCTAssertEqual(a("10/05"), "2")      // both numbers 12 or less: a sum, not a date (review)
        XCTAssertEqual(a("12/10"), "1.2")
        XCTAssertEqual(a("2026 - 24"), "2002")
        XCTAssertEqual(a("5 km in mi"), "3.11 mi")
        XCTAssertEqual(a("3pm in Tokyo"), "23:00 Tokyo")
        XCTAssertEqual(a("100 usd in sek"), nil)
        XCTAssertEqual(a("100 eur in sek"), "1 100.00 SEK")
        XCTAssertNil(a("42")); XCTAssertNil(a("1/0")); XCTAssertNil(a("5/3 d"))
    }
    func testEveryMacZone() {
        XCTAssertEqual(a("15:30 in Kuala Lumpur"), "22:30 Kuala Lumpur")   // Stockholm CET = UTC+1, KL = UTC+8: 15:30 + 7 h
        XCTAssertEqual(a("12:00 in Ho Chi Minh"), "18:00 Ho Chi Minh")
        XCTAssertEqual(a("12:00 in dar es salaam"), "14:00 Dar es Salaam")
        XCTAssertEqual(a("12:00 in Tokyo"), "20:00 Tokyo")
    }
    func testTranslateParse() {
        XCTAssertEqual(Translate.parse("sv thank you"), Translate.Ask(target: "sv", text: "thank you"))
        XCTAssertEqual(Translate.parse("de  good morning")?.text, "good morning")
        for q in ["en", "sv", "sv ", "sv 123", "svx hello", "SV hello", "fr hello", "english hello", "hello sv"] { XCTAssertNil(Translate.parse(q), q) }
        XCTAssertEqual(Translate.detect("thank you very much"), "en")
        XCTAssertEqual(Translate.detect("tack så mycket för hjälpen"), "sv")
        XCTAssertEqual(Translate.detect("vielen Dank für Ihre Hilfe"), "de")
    }
}
