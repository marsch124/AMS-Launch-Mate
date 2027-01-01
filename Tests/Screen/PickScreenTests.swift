import XCTest
import AppKit

/// 0.50.1: a new key that runs an Apple Shortcut, picked from the searched list. Test copy only (own identity,
/// its own empty folder). It opens windows, so it is run only when the Mac is free.
final class PickScreenTests: XCTestCase {
    func testPickAShortcutForAKey() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pick-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let app = XCUIApplication()
        app.launchEnvironment = ["AMS_LAUNCH_FOLDER": folder.path, "AMS_LAUNCH_DEMO": "1"]
        app.launch()
        let copy = try XCTUnwrap(NSRunningApplication.runningApplications(withBundleIdentifier: "com.schabbauer.AMSLaunchMate.check").first?.bundleURL)
        NSWorkspace.shared.open([URL(string: "amslaunch://page/keys")!], withApplicationAt: copy, configuration: NSWorkspace.OpenConfiguration())
        let new = app.buttons["newKey"]
        XCTAssertTrue(new.waitForExistence(timeout: 10))
        new.click()
        app.radioButtons["Shortcut"].click()
        let button = app.buttons["keyShortcut"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.click()
        let search = app.textFields["keyShortcut-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'keyShortcut-row-'")).firstMatch
        try XCTSkipUnless(first.waitForExistence(timeout: 10), "no Apple Shortcuts on this Mac")
        let name = String(first.identifier.dropFirst("keyShortcut-row-".count))
        search.typeText(String(name.prefix(3)))
        app.buttons["keyShortcut-row-" + name].click()
        XCTAssertTrue(button.label.contains(name))
    }
}
