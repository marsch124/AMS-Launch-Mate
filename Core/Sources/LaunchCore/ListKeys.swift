import Foundation

/// 0.42: keys on every list. Lines 1–9 have ⌘1…⌘9, lines 10–35 have ⌥A…⌥Z (35 lines in all).
/// ⌘ letters stay with the Mac (copy, paste, undo, select all…). Letters are read by their key code
/// (the place on the keyboard), not the typed character: ⌥A types "å".
public enum ListKey {
    /// How many lines can have a key: 9 numbers + 26 letters.
    public static let count = 35

    /// The Mac's key codes for A…Z, in alphabet order (US/Swedish layout places).
    public static let letterCodes: [UInt16] = [0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6]
    /// The Mac's key codes for the digits 1…9 on the top row.
    public static let digitCodes: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28, 25]

    /// A key press that may mean a line or a page.
    public enum Press: Equatable {
        /// ⌘ + 1…9
        case command(Int)
        /// ⌥ + letter, 0 = A … 25 = Z
        case option(Int)
        /// ⌃ + 1…9 (pages in Settings)
        case control(Int)
    }

    /// The key shown at the left of line `index` (0-based): "⌘1"…"⌘9", "⌥A"…"⌥Z"; nil past line 35.
    public static func label(forIndex index: Int) -> String? {
        if (0..<9).contains(index) { return "⌘\(index + 1)" }
        if (9..<count).contains(index) {
            let letter = Character(UnicodeScalar(UInt8(65 + index - 9)))
            return "⌥\(letter)"
        }
        return nil
    }

    /// The line (0-based) a label stands for; nil for anything else.
    public static func index(forLabel label: String) -> Int? {
        (0..<count).first { self.label(forIndex: $0) == label }
    }

    /// Reads a key press. Exactly one of ⌘ ⌥ ⌃ must be held, without ⇧; anything else is nil.
    public static func press(keyCode: UInt16, command: Bool, option: Bool, control: Bool, shift: Bool) -> Press? {
        guard !shift, [command, option, control].filter({ $0 }).count == 1 else { return nil }
        if option {
            return letterCodes.firstIndex(of: keyCode).map { .option($0) }
        }
        guard let d = digitCodes.firstIndex(of: keyCode) else { return nil }
        return command ? .command(d + 1) : .control(d + 1)
    }

    /// The line (0-based) a ⌘ number or ⌥ letter stands for; nil for ⌃ (pages).
    public static func index(of press: Press) -> Int? {
        switch press {
        case .command(let n): return n - 1
        case .option(let l): return 9 + l
        case .control: return nil
        }
    }

    /// What a press does in Settings.
    public enum SettingsAction: Equatable {
        /// Open page i (0-based in the sidebar).
        case page(Int)
        /// Do what a click on row i (0-based) of the page's list does.
        case row(Int)
        /// The key goes on as before: while a text box has focus ⌘1…⌘9 keep their old meaning
        /// (NumberKey: page, or a snippet result while searching) and ⌥ letters type.
        case asBefore
        /// Nothing happens (the key is swallowed).
        case nothing
    }

    /// The rule for Settings: ⌃1…⌃9 always open pages 1–9. With no text box in focus, on a page with a list,
    /// ⌘1…⌘9 and ⌥A…⌥Z take its rows; on a page without a list ⌘1…⌘9 still open pages, ⌥ letters do nothing.
    public static func settingsAction(_ press: Press, textFocused: Bool, pageHasList: Bool) -> SettingsAction {
        switch press {
        case .control(let n): return .page(n - 1)
        case .command(let n):
            if textFocused { return .asBefore }
            return pageHasList ? .row(n - 1) : .page(n - 1)
        case .option(let l):
            if textFocused { return .asBefore }
            return pageHasList ? .row(9 + l) : .nothing
        }
    }
}
