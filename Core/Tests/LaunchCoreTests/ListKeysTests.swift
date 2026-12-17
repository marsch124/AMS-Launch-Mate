import XCTest
@testable import LaunchCore

final class ListKeysTests: XCTestCase {
    func testLabelsAndPressesOfEveryLine() {
        XCTAssertEqual(ListKey.label(forIndex: 0), "⌘1")
        XCTAssertEqual(ListKey.label(forIndex: 8), "⌘9")
        XCTAssertEqual(ListKey.label(forIndex: 9), "⌥A")
        XCTAssertEqual(ListKey.label(forIndex: 34), "⌥Z")
        XCTAssertNil(ListKey.label(forIndex: 35))
        XCTAssertNil(ListKey.label(forIndex: -1))
        XCTAssertEqual(ListKey.index(forLabel: "⌥C"), 11)

        // ⌘3 (key code 20) = line 3; ⌥A (key code 0, types "å") = line 10; ⌥Z (key code 6) = line 35.
        XCTAssertEqual(ListKey.press(keyCode: 20, command: true, option: false, control: false, shift: false), .command(3))
        XCTAssertEqual(ListKey.index(of: .command(3)), 2)
        let a = ListKey.press(keyCode: 0, command: false, option: true, control: false, shift: false)
        XCTAssertEqual(a, .option(0))
        XCTAssertEqual(a.flatMap(ListKey.index(of:)), 9)
        XCTAssertEqual(ListKey.press(keyCode: 6, command: false, option: true, control: false, shift: false).flatMap(ListKey.index(of:)), 34)
        // ⌘ letters stay with the Mac; ⌥⌘, ⇧ and ⌥ digits are not list keys.
        XCTAssertNil(ListKey.press(keyCode: 8, command: true, option: false, control: false, shift: false))
        XCTAssertNil(ListKey.press(keyCode: 0, command: true, option: true, control: false, shift: false))
        XCTAssertNil(ListKey.press(keyCode: 0, command: false, option: true, control: false, shift: true))
        XCTAssertNil(ListKey.press(keyCode: 18, command: false, option: true, control: false, shift: false))
        XCTAssertEqual(ListKey.press(keyCode: 18, command: false, option: false, control: true, shift: false), .control(1))

        // Settings: ⌃ = page; ⌘ on a list = row, without a list = page; in a text box as before.
        XCTAssertEqual(ListKey.settingsAction(.control(2), textFocused: true, pageHasList: true), .page(1))
        XCTAssertEqual(ListKey.settingsAction(.command(2), textFocused: false, pageHasList: true), .row(1))
        XCTAssertEqual(ListKey.settingsAction(.command(2), textFocused: false, pageHasList: false), .page(1))
        XCTAssertEqual(ListKey.settingsAction(.command(2), textFocused: true, pageHasList: true), .asBefore)
        XCTAssertEqual(ListKey.settingsAction(.option(1), textFocused: false, pageHasList: true), .row(10))
        XCTAssertEqual(ListKey.settingsAction(.option(1), textFocused: true, pageHasList: true), .asBefore)
        XCTAssertEqual(ListKey.settingsAction(.option(1), textFocused: false, pageHasList: false), .nothing)
    }
}
