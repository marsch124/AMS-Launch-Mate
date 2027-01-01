import XCTest
@testable import LaunchCore

final class PickLinesTests: XCTestCase {
    func testKeepsTheChosenOneAndAddsNothingForNone() {
        XCTAssertEqual(PickLines.keeping("Gone", in: ["A"]), ["A", "Gone"])
        XCTAssertEqual(PickLines.keeping("A", in: ["A"]), ["A"])
        XCTAssertEqual(PickLines.keeping(nil, in: ["A"]), ["A"])
        XCTAssertEqual(PickLines.keeping("", in: []), [])
    }
}
