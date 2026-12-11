import XCTest
@testable import LaunchCore

final class KeysTests: XCTestCase {
    let t1 = Date(timeIntervalSince1970: 1_800_000_000)
    let t2 = Date(timeIntervalSince1970: 1_800_000_100)
    let ctrlOpt = HotKey(keyCode: 40, modifiers: HotKey.control | HotKey.option)
    let hyper = HotKey(keyCode: 8, modifiers: HotKey.hyperModifiers)

    func key(_ id: String, _ hot: HotKey?, _ letter: String, kind: OwnKey.Kind = .app, target: String = "/Applications/Demo.app",
             removed: Date? = nil, at: Date? = nil) -> OwnKey {
        OwnKey(id: id, kind: kind, target: target, name: "Name \(id)", key: hot, letter: letter, removedAt: removed, changedAt: at)
    }

    func testOldFileHasNoKeys() throws {
        let lib = try Library.decode(Data(#"{"format":2,"groups":[],"snippets":[]}"#.utf8))
        XCTAssertEqual(lib.keys, [])
        XCTAssertGreaterThanOrEqual(Library.currentFormat, 3)   // 4 since 0.29 (desks)
    }

    func testKeyRoundTrips() throws {
        let k = key("k1", ctrlOpt, "K", kind: .web, target: "https://example.com", at: t1)
        let back = try Library.decode(Library(keys: [k]).encoded())
        XCTAssertEqual(back.keys, [k])
    }

    func testKeyText() {
        XCTAssertEqual(key("a", ctrlOpt, "k").keyText, "⌃⌥K")
        XCTAssertEqual(key("a", hyper, "c").keyText, "Hyper C")
        XCTAssertEqual(key("a", HotKey(keyCode: 96, modifiers: HotKey.option | HotKey.command), "F5").keyText, "⌥⌘F5")
        XCTAssertEqual(key("a", nil, "").keyText, "No key")
    }

    func testHyperTextForEveryWord() {
        XCTAssertEqual(hyper.text(letter: "Space"), "Hyper Space")
        XCTAssertEqual(hyper.text(letter: "F5"), "Hyper F5")
        XCTAssertTrue(hyper.isHyper)
        XCTAssertFalse(ctrlOpt.isHyper)
    }

    func testNameFollowsRenamedLink() {
        var link = Link(id: "l1", name: "Old name", target: "https://example.com")
        let k = key("a", ctrlOpt, "K", kind: .link, target: "l1")
        XCTAssertEqual(OwnKeys.name(of: k, in: Library(links: [link])), "Old name")
        link.name = "New name"
        XCTAssertEqual(OwnKeys.name(of: k, in: Library(links: [link])), "New name")
        XCTAssertEqual(OwnKeys.name(of: key("b", nil, "", kind: .web), in: Library()), "Name b")
    }

    func testBrokenLink() {
        let live = Link(id: "l1", name: "L", target: "https://example.com")
        let gone = Link(id: "l2", name: "M", target: "https://example.org", removedAt: t1)
        let lib = Library(links: [live, gone])
        XCTAssertFalse(OwnKeys.isBroken(key("a", ctrlOpt, "K", kind: .link, target: "l1"), in: lib))
        XCTAssertTrue(OwnKeys.isBroken(key("b", ctrlOpt, "K", kind: .link, target: "l2"), in: lib))
        XCTAssertTrue(OwnKeys.isBroken(key("c", ctrlOpt, "K", kind: .link, target: "nope"), in: lib))
        XCTAssertFalse(OwnKeys.isBroken(key("d", ctrlOpt, "K", kind: .web), in: lib))
    }

    func testClashWithAnotherKey() {
        let a = key("a", ctrlOpt, "K"), b = key("b", ctrlOpt, "K")
        let lib = Library(keys: [a, b])
        XCTAssertEqual(OwnKeys.clash(of: a, in: lib, picker: nil), "Name b")
        XCTAssertNil(OwnKeys.clash(of: a, in: Library(keys: [a]), picker: nil))
        XCTAssertNil(OwnKeys.clash(of: key("c", nil, ""), in: lib, picker: nil))
    }

    func testClashWithPickerAndRemoved() {
        let a = key("a", HotKey.snippetPickerDefault, "P")
        XCTAssertEqual(OwnKeys.clash(of: a, in: Library(keys: [a]), picker: HotKey.snippetPickerDefault), "The snippet picker")
        let gone = key("g", ctrlOpt, "K", removed: t1), b = key("b", ctrlOpt, "K")
        XCTAssertNil(OwnKeys.clash(of: b, in: Library(keys: [gone, b]), picker: nil))
    }

    func testCardOrder() {
        let h = key("h", hyper, "Z")
        let c = key("c", ctrlOpt, "C"), a = key("a", ctrlOpt, "A")
        let none = key("n", nil, ""), gone = key("r", ctrlOpt, "B", removed: t1)
        let broken = key("x", ctrlOpt, "D", kind: .link, target: "missing")
        let card = OwnKeys.card(Library(keys: [c, none, h, gone, broken, a]))
        XCTAssertEqual(card.map(\.id), ["h", "a", "c"])
    }

    func testCap() {
        XCTAssertEqual(KeyNames.cap(keyCode: 8, characters: "c"), "C")
        XCTAssertEqual(KeyNames.cap(keyCode: 49, characters: " "), "Space")
        XCTAssertEqual(KeyNames.cap(keyCode: 96, characters: nil), "F5")
        XCTAssertEqual(KeyNames.cap(keyCode: 123, characters: nil), "←")
        XCTAssertEqual(KeyNames.cap(keyCode: 126, characters: nil), "↑")
        XCTAssertEqual(KeyNames.cap(keyCode: 200, characters: nil), "")
        XCTAssertEqual(KeyNames.cap(keyCode: 200, characters: "  "), "")
    }

    func testHyperShortTapIsEscape() {
        var h = HyperKey()
        h.down(at: 1.0)
        XCTAssertTrue(h.isAlone)
        XCTAssertTrue(h.up(at: 1.1))
        XCTAssertFalse(h.isDown)
    }

    func testHyperHeldLongOrUsedIsNoEscape() {
        var h = HyperKey()
        h.down(at: 1.0)
        XCTAssertFalse(h.up(at: 1.0 + h.tapMax + 0.1))
        h.down(at: 5.0)
        h.otherKey()
        XCTAssertFalse(h.isAlone)
        XCTAssertFalse(h.up(at: 5.05))
    }

    func testHyperRepeatDoesNotRestartClock() {
        var h = HyperKey()
        h.down(at: 1.0)
        h.down(at: 1.2); h.down(at: 1.4)
        XCTAssertFalse(h.up(at: 1.5))
    }

    func testMappingParse() {
        XCTAssertEqual(HyperMapping.parse("(null)"), [])
        let text = "(\n        {\n        HIDKeyboardModifierMappingDst = 30064771181;\n        HIDKeyboardModifierMappingSrc = 30064771129;\n    }\n)"
        XCTAssertEqual(HyperMapping.parse(text), [HyperMapping.Pair(from: HyperMapping.capsLock, to: HyperMapping.f18)])
    }

    func testMappingState() {
        let other = HyperMapping.Pair(from: 5, to: 6)
        XCTAssertEqual(HyperMapping.state([other]), .off)
        XCTAssertEqual(HyperMapping.state([HyperMapping.Pair(from: HyperMapping.capsLock, to: HyperMapping.f18)]), .on)
        XCTAssertEqual(HyperMapping.state([HyperMapping.Pair(from: HyperMapping.capsLock, to: 7)]), .takenByOther)
    }

    func testMappingChange() {
        let other = HyperMapping.Pair(from: 5, to: 6)
        let ours = HyperMapping.Pair(from: HyperMapping.capsLock, to: HyperMapping.f18)
        XCTAssertEqual(HyperMapping.change([other], on: true), [other, ours])
        XCTAssertEqual(HyperMapping.change([other, ours], on: false), [other])
        XCTAssertNil(HyperMapping.change([ours], on: true))
        XCTAssertNil(HyperMapping.change([other], on: false))
        let taken = [HyperMapping.Pair(from: HyperMapping.capsLock, to: 7)]
        XCTAssertNil(HyperMapping.change(taken, on: true))
        XCTAssertNil(HyperMapping.change(taken, on: false))
    }

    func testMappingJSON() {
        XCTAssertEqual(HyperMapping.json([HyperMapping.Pair(from: 1, to: 2)]),
                       #"{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":1,"HIDKeyboardModifierMappingDst":2}]}"#)
        XCTAssertEqual(HyperMapping.json([]), #"{"UserKeyMapping":[]}"#)
    }

    func testShortcutsParse() {
        XCTAssertEqual(Shortcuts.parse(list: "Zebra\n\n  banana \nApple\nZebra\n"), ["Apple", "banana", "Zebra"])
    }

    func testShortcutCandidate() {
        let c = Shortcuts.candidate("Morning list")
        XCTAssertEqual(c.id, "shortcut:Morning list")
        XCTAssertEqual(c.title, "Morning list")
        XCTAssertEqual(Shortcuts.name(of: c), "Morning list")
        XCTAssertNil(Shortcuts.name(of: Candidate(id: "app:/x", kind: .app, title: "X")))
    }

    func testShortcutEditLinkEscapes() {
        XCTAssertEqual(Shortcuts.editLink("Tea & toast"), "shortcuts://open-shortcut?name=Tea%20%26%20toast")
    }

    func testSyncNewerKeyWins() {
        var a = key("k", ctrlOpt, "K", at: t1), b = key("k", hyper, "C", at: t2)
        a.name = "old"; b.name = "new"
        XCTAssertEqual(Library.merged(base: Library(keys: [a]), with: Library(keys: [b])).keys[0].name, "new")
        XCTAssertEqual(Library.merged(base: Library(keys: [b]), with: Library(keys: [a])).keys[0].name, "new")
    }

    func testStampedMarksNewKey() {
        let old = Library(keys: [key("a", ctrlOpt, "K", at: t1)])
        var new = old
        new.keys.append(key("b", hyper, "C"))
        let s = new.stamped(after: old, now: t2)
        XCTAssertEqual(s.keys[0].changedAt, t1)
        XCTAssertEqual(s.keys[1].changedAt, t2)
    }
}
