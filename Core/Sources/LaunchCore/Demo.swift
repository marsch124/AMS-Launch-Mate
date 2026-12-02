import Foundation

/// Invented things for the pictures in "How it works" and for checks. Never the user's real data.
public enum Demo {
    public static func library() -> Library {
        let mine = SnippetGroup(id: "demo-letters", name: "Letters", colour: "magenta", prefix: ";")
        let signs = SnippetGroup(id: "demo-signs", name: "Signs", colour: "blue", prefix: "!!")
        return Library(
            groups: [mine, signs],
            snippets: [
                Snippet(id: "demo-1", groupID: mine.id, name: "Kind regards", keyword: "reg", text: "Kind regards,\nAlex Example"),
                Snippet(id: "demo-2", groupID: mine.id, name: "Reply: thank you", keyword: "ty",
                        text: "Hello {ask:Name},\n\nthank you for your message of {date -1d:long}. {cursor}\n\nKind regards,\nAlex Example"),
                Snippet(id: "demo-3", groupID: mine.id, name: "Today's date", keyword: "today", text: "{date:long}"),
                Snippet(id: "demo-4", groupID: mine.id, name: "Return address", keyword: "addr", text: "Alex Example\n1 Sample Street\n123 45 Exampletown"),
                Snippet(id: "demo-5", groupID: signs.id, name: "Command key", keyword: "cmd", text: "⌘"),
                Snippet(id: "demo-6", groupID: signs.id, name: "Option key", keyword: "opt", text: "⌥"),
            ],
            links: [
                Link(id: "demo-l1", name: "Reading list", keyword: "rl", target: "https://example.com/reading"),
                Link(id: "demo-l2", name: "Weather page", keyword: "we", target: "https://example.com/weather"),
                Link(id: "demo-l3", name: "Recipes folder", keyword: "", target: "~/Documents/Recipes"),
                Link(id: "demo-l4", name: "Capture a task", keyword: "cap", target: "amspara://capture"),
            ],
            shortNames: [ShortName(id: "demo-s1", short: "rem", appPath: "/System/Applications/Reminders.app")],
            offApps: ["com.apple.Terminal"],
            keys: [
                OwnKey(id: "demo-k1", kind: .app, target: "/System/Applications/Calendar.app", name: "Calendar",
                       key: HotKey(keyCode: 8, modifiers: HotKey.hyperModifiers), letter: "C"),
                OwnKey(id: "demo-k2", kind: .app, target: "/System/Applications/Notes.app", name: "Notes",
                       key: HotKey(keyCode: 45, modifiers: HotKey.hyperModifiers), letter: "N"),
                OwnKey(id: "demo-k3", kind: .link, target: "demo-l1", name: "Reading list",
                       key: HotKey(keyCode: 15, modifiers: HotKey.hyperModifiers), letter: "R"),
                OwnKey(id: "demo-k4", kind: .place, target: "~/Documents/Recipes", name: "Recipes",
                       key: HotKey(keyCode: 3, modifiers: HotKey.control | HotKey.option), letter: "F"),
                OwnKey(id: "demo-k5", kind: .shortcut, target: "Good night", name: "Good night",
                       key: HotKey(keyCode: 5, modifiers: HotKey.hyperModifiers), letter: "G"),
                OwnKey(id: "demo-k6", kind: .web, target: "https://example.com/weather", name: "example.com",
                       key: HotKey(keyCode: 96, modifiers: HotKey.option | HotKey.command), letter: "F5"),
            ]
        )
    }

    public static func uses(now: Date = Date()) -> Uses {
        Uses(byKey: [
            "app:/System/Applications/Reminders.app": Use(count: 14, last: now),
            "link:demo-l1": Use(count: 6, last: now),
            "snippet:demo-1": Use(count: 9, last: now),
        ])
    }

    /// Units per 1 EUR (invented round numbers).
    public static let rates: [String: Double] = ["EUR": 1, "SEK": 11, "USD": 1.1, "GBP": 0.85, "NOK": 11.5, "DKK": 7.45, "CHF": 0.95, "JPY": 160]
}
