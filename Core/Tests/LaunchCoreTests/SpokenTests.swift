import XCTest
@testable import LaunchCore

final class SpokenTests: XCTestCase {
    func testOwnWordsOnlyWhenWrittenAndOn() throws {
        XCTAssertEqual(Spoken.words(" Bank ", isOn: true), "Bank")
        XCTAssertNil(Spoken.words("  ", isOn: true))
        XCTAssertNil(Spoken.words("Bank", isOn: false))
        // Old files without the field still read, silent.
        let old = #"{"id":"a","name":"Swedbank","keyword":"sw","target":"https://swedbank.se"}"#
        let link = try JSONDecoder().decode(Link.self, from: Data(old.utf8))
        XCTAssertEqual(link.say, "")
        var l2 = link; l2.say = "Bank"
        let back = try JSONDecoder().decode(Link.self, from: JSONEncoder().encode(l2))
        XCTAssertEqual(back.say, "Bank")
    }
}
