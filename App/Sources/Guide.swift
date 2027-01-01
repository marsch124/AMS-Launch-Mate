import SwiftUI
import AppKit

// "How it works" and "What's new" of AMS Launch Mate. Everything to edit is in the lists of `GuideData`:
// `parts` (one picture and a few one-sentence lines per part), `signs` and `releases` (newest first).

enum Guide {
    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.4"
    }
    static var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "5"
    }
}

// MARK: - The data

/// One line under a picture: one short sentence. A number ties it to the numbered circle on the picture.
struct GuideLine: Identifiable {
    let id = UUID()
    let number: Int?
    let text: String
    init(_ text: String) { number = nil; self.text = text }
    init(_ number: Int, _ text: String) { self.number = number; self.text = text }
}

/// One part of "How it works".
struct GuidePart: Identifiable {
    var id: String { title }
    let title: String
    let symbol: String
    let colour: Color
    /// The picture's name: "<name>-day.png" and "<name>-night.png" in the app. nil = no picture.
    let picture: String?
    let lines: [GuideLine]
    /// Numbered circles on the picture: number, and the place as 0…1 from the left and from the top.
    var marks: [(number: Int, x: Double, y: Double)] = []
}

/// A sign in "Signs in this app".
struct GuideSign: Identifiable {
    enum Sample {
        case symbol(String, Color)
        case words(String, Color)
        case capsule(String)
        case dot(Color)
        /// The menu bar rocket (drawn by the app; Apple has no rocket symbol).
        case rocket
    }
    let id = UUID()
    let sample: Sample
    let meaning: String
}

/// One version in "What's new": small headings, each with plain-word bullets.
struct Release: Identifiable {
    var id: String { version }
    let version: String
    let date: String
    let sections: [(heading: String, items: [String])]
    var closing: String? = nil
}

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "The bar", symbol: "magnifyingglass", colour: Palette.bar, picture: "guide-bar", lines: [
            GuideLine("Tap ⌘ twice, quickly, in any app to open the bar."),
            GuideLine("Type a few letters: apps, links, snippets and Mac commands appear."),
            GuideLine("↩ does what the chosen line says, Esc closes. What you pick often moves to the top."),
            GuideLine("Your own AMS apps come first, and what you pick often rises."),
            GuideLine("Type a space first to find files and folders on the Mac."),
            GuideLine("⌘, opens Settings on the page that fits the chosen line (snippet, link or web search); so does the small gear at the right of the key strip."),
            GuideLine("In Settings, Esc or ⌘W closes the window and ⌘F jumps to the snippet search; the small line under the version says so."),
            GuideLine("Every list has keys: ⌘1 to ⌘9 on its first nine lines, ⌥A to ⌥Z on the next 26, shown in grey on each line."),
            GuideLine("In the bar the key runs that line; in Settings it opens the row like a click (on Focus timer it starts the plan)."),
            GuideLine("⌃1 to ⌃9 open the first nine Settings pages (hold ⌃ to see their numbers); ⌘1 to ⌘9 still do on pages without a list."),
            GuideLine("While you type in a text box, nothing changes: ⌥ letters still type."),
            GuideLine("In Settings, N (or ⌘N) is the page's New button: new snippet, link, web search, short name, key or desk setup."),
            GuideLine("With the field empty, ↑ brings back the last words you typed; a grey hint at the right shows them."),
            GuideLine("⌃⌫ hides the chosen app, command or Shortcut line; Settings › Removed brings it back."),
        ]),
        GuidePart(title: "Sums and conversions", symbol: "equal.circle", colour: Palette.colour(named: "pink"), picture: "guide-sums", lines: [
            GuideLine("Type a sum, such as 15% of 240, and the answer appears on top."),
            GuideLine("Units work too: 5 km in mi, or 20 c in f."),
            GuideLine("So do money (100 usd in sek) and times (3pm in Tokyo)."),
            GuideLine("↩ copies the answer."),
        ]),
        GuidePart(title: "Web addresses and searches", symbol: "magnifyingglass.circle", colour: Palette.searches, picture: "guide-web", lines: [
            GuideLine("Type a web address, such as example.com, and ↩ opens it."),
            GuideLine("Type a short word, a space and words to search: g red cats."),
            GuideLine("Ready: g Google, yt YouTube, w Wikipedia, m Maps, d DuckDuckGo."),
            GuideLine("Add or change them in Settings › Web searches."),
        ]),
        GuidePart(title: "Mac actions", symbol: "command", colour: Palette.colour(for: .command), picture: "guide-actions", lines: [
            GuideLine("Type a System Settings page by name, such as Bluetooth, to open it."),
            GuideLine("CleanShot lines take a screenshot, record the screen or read text; Settings › The bar can switch them off."),
            GuideLine("Switch day and night look turns the whole Mac light or dark."),
            GuideLine("Type batt for every connected device: Mac, keyboard, mouse, headphones, speakers."),
            GuideLine("Internet speed test opens the Speed window: last numbers, a Run speed test button (about 20 seconds), a box \"What it means\" and five live graphs with time marks (a count-up timer runs during the test; magenta ping, violet Wi-Fi, blue download, brown upload, olive web address lookup)."),
            GuideLine("\"What it means\" says Very good, Good, So-so or Bad in plain words for ping, download, upload, Wi-Fi signal and web address lookup, then one sentence \"In short\"."),
            GuideLine("\"Trace the way\" shows the route to the internet, hop by hop (about 10 seconds); \"Earlier speed tests\" keeps the last 10."),
            GuideLine("Type ip, wifi, net or ping for blue lines with your Wi-Fi signal, addresses (also the router and the DNS server) and ping."),
            GuideLine("Type timer 3 for a 3 minute timer; timer 30s or timer 2h also work, and so do 10m, 2h or 90 sec alone."),
            GuideLine("While a timer runs, the time left shows in small dark orange numbers beside the rocket; a little star twinkles on the rocket about every 5 seconds and a tiny one above the numbers every 2 to 5 seconds, and every second in the last 10 seconds (switch: Settings › The bar › Sparkles)."),
            GuideLine("A timer that ended while the app was closed still tells you when you open it again."),
        ]),
        GuidePart(title: "Focus timer", symbol: "target", colour: Palette.plans, picture: "guide-plans", lines: [
            GuideLine(1, "Settings › Focus timer lists your plans; Hyper B opens it. The round ▶ starts a plan, a click on it opens it to change."),
            GuideLine(2, "Each step has a name, minutes and a colour (click a dot); drag ≡ to change the order."),
            GuideLine("Add step offers your ready-made steps (Prepare 5, Work 25, Pause 3, Movement 2, Clean up 5) and an own step; \"Change these steps…\" changes the list."),
            GuideLine("The icon pop-up has a search box over all of Apple's icons (about 7,000): type cup, run or book. With the box empty, your recent icons come first."),
            GuideLine("Each plan can have its own icon (shown here, in the bar and in the rocket's menu) and Spotify music."),
            GuideLine("Each step has an icon too, picked by its name (Work laptop, Pause cup, Movement walker, Prepare list, Clean up box); click it to choose another."),
            GuideLine("While a step runs, its icon sits between the rocket and the time in the menu bar, in the step's colour."),
            GuideLine("Sound while it runs: Nothing, a Spotify playlist (paste its link), or Waves, Rain, White, Pink or Brown noise with a volume slider and Listen."),
            GuideLine("The sound starts with the plan and stops when it ends or you stop it."),
            GuideLine("Quiet during breaks (on by itself): the sound or Spotify stops in Pause, Break or Rest steps and comes back with the next step."),
            GuideLine("The colour follows the name, as in your ready-made steps (Work green, Pause blue, Movement pink, Prepare and Clean up orange); pick another if you like."),
            GuideLine("Typing focus or plan, or the plan's name, in the bar shows a line \"Focus: name\"; Return starts it."),
            GuideLine("The rocket counts down the step that runs, in that step's colour, then the next step starts by itself."),
            GuideLine("A sound plays and a voice says the new step, such as \"Work, 25 minutes\" (a switch in the plan turns the voice off)."),
            GuideLine("Click the rocket: a tick marks the steps done, ▶ the step now; Skip and Stop are underneath."),
            GuideLine("In a plan, Save keeps your changes in it; Save as new keeps the plan as it was and makes a new one (same name → … copy)."),
            GuideLine("Settings › Keys can give one plan its own key that starts it at once (web address amslaunch://plan/ and the plan's name)."),
            GuideLine("Bell menu on a step: tick the minutes before the end that warn you (on at 1 min for both Pauses in Deep work). Dark yellow full screen = a step is done (it names the next one)."),
            GuideLine("Each finished plan is counted: the page, the bar line and the rocket's menu say how often this week (Monday to Sunday)."),
            GuideLine("At the end the big green window says the plan is done; a quit or restart does not stop a plan."),
        ], marks: [(1, 0.10, 0.10), (2, 0.145, 0.48)]),
        GuidePart(title: "iPad and desk setups", symbol: "ipad.landscape", colour: Palette.colour(named: "red"), picture: nil, lines: [
            GuideLine("ipadext: the iPad near the Mac becomes an extended screen; it also ends mirroring."),
            GuideLine("ipadoff: the iPad is an iPad again."),
            GuideLine("ipadmirror: the iPad shows the Mac's own screen."),
            GuideLine("ipadwin: the window of the app you were in moves to the iPad, shrunk to fit if it is bigger."),
            GuideLine("ipadleft or ipadright: the iPad screen sits left or right of the Mac; the mouse crosses over that edge."),
            GuideLine("If the iPad is off, these lines switch it on first."),
            GuideLine("bright 40: sets the Mac's own screen to 40 %; bright alone offers 25, 50, 75 and 100 %."),
            GuideLine("Settings › Desk setups: a name, the iPad, its side, the brightness and the apps."),
            GuideLine("Each app opens on the Mac screen or on the iPad; the iPad works only with Extended screen."),
            GuideLine("Type desk and press Return on a setup: everything is done in order, then the bar says it is ready."),
            GuideLine("Each app has a Place: Where it opens, Full screen, Left half, Right half, Left third, Right two thirds, or As you placed it."),
            GuideLine("Use how the windows are now: arrange the windows by hand, press it, and Launch Mate remembers them. It needs Accessibility."),
            GuideLine("Apps that are not open are left as they were, and the page tells you which."),
            GuideLine("A step that fails shows in amber. Setups follow you to your other Mac through iCloud."),
        ]),
        GuidePart(title: "Apple Shortcuts", symbol: "square.2.layers.3d", colour: Palette.colour(for: .command), picture: "guide-shortcuts", lines: [
            GuideLine("Every Shortcut of the Mac is a line in the bar."),
            GuideLine("Type its name, or the word shortcut, to find it."),
            GuideLine("↩ runs it, and the bar says Running…"),
            GuideLine("⌘↩ opens it in the Shortcuts app, to change it."),
            GuideLine("A Shortcut can have a key of its own."),
        ]),
        GuidePart(title: "Files", symbol: "doc", colour: Palette.files, picture: "guide-files", lines: [
            GuideLine("Type a space, then part of a name: files and folders from the whole Mac appear."),
            GuideLine("Type in and some words to find files that have those words inside."),
            GuideLine("Type ~ or / first to walk through folders; ⇥ goes inside a folder."),
            GuideLine("↩ opens, ⌘↩ shows in Finder, ⌥↩ copies the path, ⌘Y looks at it."),
            GuideLine("On an app line, ⇥ shows the last files that app opened."),
            GuideLine("Type received or from iphone to list the newest files the iPhone sent to Downloads › Hand Over."),
        ]),
        GuidePart(title: "Collecting files", symbol: "tray.full", colour: Palette.files, picture: "guide-collect", lines: [
            GuideLine("⌥↑ puts the chosen file in your collection."),
            GuideLine("⌥↑ on a collected file takes it out again."),
            GuideLine("A line under the field says what is collected; a small tray mark sits on each collected file."),
            GuideLine("With the field empty, the bar offers to open all, show all in Finder or copy them."),
            GuideLine("The collection stays until you use one of the five lines, or quit the app."),
            GuideLine("\"Send all to the iPhone\" sends the collected files through AMS Hand Over Mac."),
        ]),
        GuidePart(title: "Snippets", symbol: "text.cursor", colour: Palette.snippets, picture: "guide-snippets", lines: [
            GuideLine("Type a keyword in any app and it turns into your text."),
            GuideLine("The text is typed for you; the clipboard is never touched."),
            GuideLine("Say when done: words of your own spoken when a snippet, link, web search or key is done; empty = silent."),
            GuideLine("A group has a colour and an optional sign in front, such as a semicolon; its On switch is in Edit group."),
            GuideLine("Snippets rest in password fields and in apps you switch them off for."),
            GuideLine("Words from inside a snippet's text find it in the bar too, below the name matches."),
            GuideLine("Backspace right after a keyword turned into text brings the keyword back; the switch is under Options on the Snippets page."),
            GuideLine("On the Snippets page, Options holds Off in apps, the Backspace switch and the Alfred note."),
        ]),
        GuidePart(title: "The snippet window", symbol: "square.and.pencil", colour: Palette.snippets, picture: "guide-snippet-editor", lines: [
            GuideLine("Each field has its own colour and icon: name, keyword, group, spoken words, text. The other edit windows use the same colours."),
            GuideLine("The coloured buttons under the text put in today's date, the time, the clipboard, the cursor place or a question."),
            GuideLine("⌘↩ saves, also while typing in the text; esc cancels. The keys sit in grey inside the buttons."),
            GuideLine("A keyword that is taken gets a red line and up to three free ones as orange buttons; click one to use it."),
            GuideLine("A keyword that starts with another snippet's keyword gets a red line too: the shorter one would always fire first."),
        ]),
        GuidePart(title: "Snippet picker and new snippets", symbol: "text.badge.plus", colour: Palette.snippets, picture: "guide-picker", lines: [
            GuideLine("⌥⌘P opens the bar with snippets only; ↩ types the one you pick."),
            GuideLine("Change or switch off that key in Settings › The bar."),
            GuideLine("Mark text in any app, then choose New snippet from marked text."),
            GuideLine("Type a colon and a name (:thumb) in the bar for an emoji; two colons work too."),
            GuideLine("A red line warns when Alfred expands the same keywords too."),
            GuideLine("Type ams and two letters (amsdm) to get AMS Deck Mate; type AMS in the bar to list all your apps."),
            GuideLine("A new AMS app on this Mac gets its line by itself."),
        ]),
        GuidePart(title: "Fill-in snippets", symbol: "questionmark.bubble", colour: Palette.colour(named: "brown"), picture: "guide-fillin", lines: [
            GuideLine("Write {ask:Name} in a snippet to be asked for a word."),
            GuideLine("A small window asks, then the text is typed with your answer."),
            GuideLine("{date}, {time} and {clipboard} fill in by themselves."),
            GuideLine("{date -1d:long} shifts the date, and {cursor} leaves the cursor there."),
        ]),
        GuidePart(title: "Links and short names", symbol: "link", colour: Palette.links, picture: "guide-links", lines: [
            GuideLine("A link opens a web page, a page inside an app or a folder."),
            GuideLine("Give it a short name, such as rl, and typing rl finds it first."),
            GuideLine("Apps can have short names too, such as rem for Reminders."),
            GuideLine("⌘↩ on a link copies its address instead."),
        ]),
        GuidePart(title: "A key of its own", symbol: "keyboard", colour: Palette.keys, picture: "guide-keys", lines: [
            GuideLine("Give an app, a link, a folder, a web address or a Shortcut a key."),
            GuideLine("Press that key in any app and the thing opens."),
            GuideLine("Add one in Settings › Keys: choose the thing, then Record key…"),
            GuideLine("A key needs ⌘, ⌃ or ⌥, and a key already used here is refused."),
            GuideLine("An amber line says when another app took the key first."),
        ]),
        GuidePart(title: "The Hyper key", symbol: "capslock", colour: Palette.keys, picture: "guide-hyper", lines: [
            GuideLine("Switch on Caps Lock is the Hyper key, in Settings › Keys."),
            GuideLine("Hold Caps Lock and press a key: it counts as ⌃⌥⇧⌘ together."),
            GuideLine("A short tap on Caps Lock alone is Escape."),
            GuideLine("Hold it alone for a second and the card of your keys shows."),
            GuideLine("Caps Lock writes no capitals while this is on; switching it off gives them back."),
        ]),
        GuidePart(title: "The three looks", symbol: "paintpalette", colour: Palette.shortNames, picture: "guide-looks", lines: [
            GuideLine("Slim list: every line says in grey what it is."),
            GuideLine("Coloured groups: each kind under its own heading, and the look the bar starts with."),
            GuideLine("List with a preview: a panel shows the line you are on."),
            GuideLine("Choose in Settings › The bar."),
        ]),
        GuidePart(title: "Bring over from Alfred", symbol: "square.and.arrow.down", colour: Palette.alfred, picture: "guide-alfred", lines: [
            GuideLine("It copies your snippets and simple open-a-page workflows from Alfred."),
            GuideLine("Nothing in Alfred changes, and a second run only adds what is new."),
            GuideLine("Your file is kept first, under a dated name, in Safety copies."),
            GuideLine("A group with plain-letter keywords starts switched off, so ordinary words never set it off."),
            GuideLine("In Edit group, give such a group a sign to type first, then switch On."),
        ]),
        GuidePart(title: "iCloud", symbol: "icloud", colour: Palette.cloud, picture: "guide-icloud", lines: [
            GuideLine("Your snippets, links, short names and searches also live in one file in iCloud."),
            GuideLine("A second Mac with Launch Mate gets the same things by itself."),
            GuideLine("If both Macs change one thing, the newer change wins; nothing is deleted."),
            GuideLine("The page shows if you are in step, and has Show in Finder and Sync now."),
            GuideLine("What you pick often and the look of the bar stay on each Mac."),
        ]),
        GuidePart(title: "Permissions", symbol: "lock.shield", colour: Palette.permissions, picture: "guide-permissions", lines: [
            GuideLine("Input Monitoring lets the app notice two taps on ⌘ and your keywords."),
            GuideLine("Accessibility lets it type a snippet where your cursor is."),
            GuideLine("Allow each once in System Settings, then reopen the app."),
            GuideLine("Without Accessibility, a snippet chosen in the bar goes to the clipboard."),
        ]),
        GuidePart(title: "Weeks and dates", symbol: "calendar", colour: Palette.colour(for: .answer), picture: "guide-weeks", lines: [
            GuideLine("Type week, or w12, v12 or week 12, for the week number and its Monday to Sunday."),
            GuideLine("Type a date, such as 24 dec or 2026-12-24, for its weekday, week number and days to go."),
            GuideLine("days until 24 dec counts the days; today + 6 weeks or 15 mar - 3 months does the sum."),
            GuideLine("↩ copies the answer; Swedish and German words work too."),
        ]),
        GuidePart(title: "Translate", symbol: "character.bubble", colour: Palette.colour(for: .answer), picture: "guide-translate", lines: [
            GuideLine("Type sv, en or de, a space and your words: sv thank you gives tack."),
            GuideLine("↩ copies the translation; it is done by the Mac itself."),
            GuideLine("An amber line says when the language is not downloaded yet; ↩ opens the Mac's page for it."),
        ]),
        GuidePart(title: "Hand Over and the iPhone", symbol: "iphone.and.arrow.forward", colour: Palette.colour(for: .command), picture: "guide-handover", lines: [
            GuideLine("Type hand over or capture for its six lines; ↩ starts a capture or opens the app."),
            GuideLine("⌃↩ on a file sends it to the iPhone through AMS Hand Over Mac; the key strip shows it only when Hand Over is installed."),
            GuideLine("Type received or from iphone to see what the iPhone sent."),
            GuideLine("An amber line says when Hand Over is missing, or older than 0.20 and so only opens the app."),
        ]),
        GuidePart(title: "Screenshot history", symbol: "photo.on.rectangle", colour: Palette.colour(for: .command), picture: nil, lines: [
            GuideLine("Type history, screenshots or hist to list the newest captures from AMS Hand Over Mac."),
            GuideLine("Add a word, such as hist mail, to find screenshots by the text in them."),
            GuideLine("Each line shows a small picture of the screenshot; the preview beside the list shows it bigger."),
            GuideLine("↩ copies the picture, then paste it with ⌘V."),
            GuideLine("⌘↩ opens it in Hand Over with its marks still changeable; ⌘Y looks at it big."),
            GuideLine("⌃↩ sends it to the iPhone; ⌥↩ copies its path."),
            GuideLine("It needs AMS Hand Over Mac 0.24 or newer."),
        ]),
        GuidePart(title: "Quit, restart, eject, mute, Bluetooth", symbol: "power", colour: Palette.colour(for: .command), picture: "guide-macactions", lines: [
            GuideLine("Type quit to list the open apps; ↩ quits one, ⌘↩ force quits it after asking."),
            GuideLine("Restart the Mac, Shut down the Mac and Log out use the Mac's own question first."),
            GuideLine("Eject all disks, and Mute or Unmute, show a short note when done."),
            GuideLine("Type connect or disconnect and a name, such as connect air, for a Bluetooth device."),
        ]),
        GuidePart(title: "Add to PARAGON", symbol: "checklist", colour: Palette.colour(for: .command), picture: "guide-paragon", lines: [
            GuideLine("Type todo, task or td and your words: buy milk."),
            GuideLine("↩ puts it into PARAGON's inbox without opening PARAGON."),
            GuideLine("An amber line says when PARAGON is not on this Mac."),
        ]),
        GuidePart(title: "Self-check", symbol: "stethoscope", colour: Palette.selfCheck, picture: nil, lines: [
            GuideLine("Settings › Self-check shows if each listener, the keeper and your file are fine."),
            GuideLine("Check now wakes a listener the Mac switched off."),
            GuideLine("A red line in the bar means a listener stopped more than 3 times in a day."),
            GuideLine("The log lists starts, crashes and stuck tools; Show the log opens it."),
        ]),
        GuidePart(title: "Signs in this app", symbol: "signpost.right", colour: Palette.guide, picture: nil, lines: []),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .symbol("app", Palette.colour(for: .app)), meaning: "Violet: an app."),
        GuideSign(sample: .symbol("link", Palette.colour(for: .link)), meaning: "Orange: a link."),
        GuideSign(sample: .symbol("text.cursor", Palette.colour(for: .snippet)), meaning: "Magenta: a snippet."),
        GuideSign(sample: .symbol("command", Palette.colour(for: .command)), meaning: "Indigo: a Mac command."),
        GuideSign(sample: .symbol("equal.circle", Palette.colour(for: .answer)), meaning: "Blue: an answer — a sum, a conversion, a battery level, a speed, an address, Wi-Fi or ping, or a timer."),
        GuideSign(sample: .symbol("magnifyingglass", Palette.colour(for: .link)), meaning: "Orange magnifier: a web search."),
        GuideSign(sample: .words("Snippets only", Palette.snippets), meaning: "The bar is the snippet picker: only snippets are found."),
        GuideSign(sample: .capsule("rl"), meaning: "What you type: a short name or a snippet keyword."),
        GuideSign(sample: .words("↩ Open", .primary), meaning: "What Return does with the chosen line: Open, Type it, Run or Copy."),
        GuideSign(sample: .words("⌘ ⌘", .secondary), meaning: "Two taps on ⌘ open and close the bar."),
        GuideSign(sample: .words("⌘1 … ⌘9", .secondary), meaning: "Hold ⌘ and press the number to take that line at once."),
        GuideSign(sample: .words("⌥A … ⌥Z", .secondary), meaning: "Beside lines 10 to 35 of a list: hold ⌥ and press the letter to take that line."),
        GuideSign(sample: .words("⌃1", .secondary), meaning: "Beside a page name in Settings while ⌃ is held: that key opens the page."),
        GuideSign(sample: .words("⌘,", .secondary), meaning: "Opens Settings from the open bar, on the page that fits the chosen line (the small gear at the right of the key strip does the same)."),
        GuideSign(sample: .words("⌘W", .secondary), meaning: "Closes the Settings window, like Esc; the small grey lines \"Esc close · ⌘F search · N new\" and \"⌘1–9 ⌥A–Z line · ⌃1–9 page\" under the version number remind you."),
        GuideSign(sample: .words("Esc", .secondary), meaning: "Closes the Settings window, like ⌘W. While you record a key or an edit page is open, Esc only cancels that."),
        GuideSign(sample: .words("⌘F", .secondary), meaning: "In Settings: jumps to Search all snippets."),
        GuideSign(sample: .words("N", .secondary), meaning: "In Settings: N or ⌘N opens the New sheet of the page you are on (not while typing in a box — then ⌘N)."),
        GuideSign(sample: .words("⌘1", .secondary), meaning: "At the left of a line in a Settings list: that key opens the line, like a click. Beside a page name while ⌘ is held (pages without a list): that key opens the page."),
        GuideSign(sample: .dot(Palette.colour(named: "magenta")), meaning: "A coloured dot: a snippet group, or a colour to pick for a focus step; a ring around it = the one chosen."),
        GuideSign(sample: .words("off", .secondary), meaning: "Grey on a group in Settings › Snippets: the group is switched off and types nothing; Edit group switches it on."),
        GuideSign(sample: .words("bar only", .secondary), meaning: "A snippet that is found in the bar but never typed by a keyword."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.colour(named: "green")), meaning: "Green tick: allowed, copied, sent, done or in step with iCloud."),
        GuideSign(sample: .symbol("text.bubble", Palette.colour(for: .answer)), meaning: "Speech bubble beside a test in the Speed window's history: you wrote a comment on it."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.colour(named: "green")), meaning: "Green tick in the Speed window: very good or good. Only there, only for a verdict; the graph lines never use green."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.colour(named: "amber")), meaning: "Amber triangle in the Speed window: so-so. Only there, only for a verdict."),
        GuideSign(sample: .symbol("xmark.octagon.fill", Palette.colour(named: "red")), meaning: "Red cross in an octagon in the Speed window: bad. Only there, only for a verdict."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.colour(named: "red")), meaning: "Red triangle in the bar or the menu: Alfred expands snippets too, the shared file cannot be read, or a key listener keeps stopping (Settings › Self-check)."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.colour(named: "amber")), meaning: "Amber triangle or amber words: needs your attention, such as a folder that cannot be reached, a newer app that wrote the shared file, or a key that another app uses already."),
        GuideSign(sample: .symbol("clock", Palette.colour(named: "amber")), meaning: "Amber clock: waiting for iCloud to bring the file to this Mac."),
        GuideSign(sample: .words("Red words", Palette.colour(named: "red")), meaning: "Something went wrong, such as Alfred expanding the same snippets, a key used twice inside Launch Mate or a shared file that cannot be read (a red triangle)."),
        GuideSign(sample: .symbol("doc", Palette.files), meaning: "Olive: a file or a folder."),
        GuideSign(sample: .symbol("icloud", Palette.cloud), meaning: "Cloud colour: the iCloud page."),
        GuideSign(sample: .symbol("tray.full", Palette.files), meaning: "A small tray: the file is in the collection."),
        GuideSign(sample: .symbol("keyboard", Palette.keys), meaning: "Sky: the Keys page. A grey cap with a key on it is the key that opens the thing."),
        GuideSign(sample: .words("Hyper C", Palette.keys), meaning: "Hyper on a cap: Caps Lock held, or ⌃⌥⇧⌘ together, with that key."),
        GuideSign(sample: .words("Amber detail", Palette.colour(named: "amber")), meaning: "Amber words under a line: that line needs something first — AMS Hand Over Mac is missing or older than 0.20, PARAGON is not on this Mac, or a translation language is not downloaded (with an amber triangle)."),
        GuideSign(sample: .words("Connecting…", .secondary), meaning: "A grey note with three dots in the bar: busy, wait a moment."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.colour(named: "green")), meaning: "Green tick with a short note in the bar (Sent to the iPhone, Sent to PARAGON, Connected, Muted): it worked."),
        GuideSign(sample: .words("Could not connect", Palette.colour(named: "amber")), meaning: "An amber note in the bar, shown 2 seconds: it did not work, and the note says why."),
        GuideSign(sample: .words("↑ last: invoice", .secondary), meaning: "Grey hint in the empty field: ↑ brings back the last words you typed."),
        GuideSign(sample: .words("⌃⌫ Hide", .secondary), meaning: "Key strip: ⌃⌫ hides the chosen line from the bar; it waits in Settings › Removed › Hidden from the bar."),
        GuideSign(sample: .words("⌃↩ To iPhone", .secondary), meaning: "Key strip: ⌃↩ sends the chosen file to the iPhone; it shows only when AMS Hand Over Mac is installed."),
        GuideSign(sample: .symbol("photo", Palette.colour(for: .command)), meaning: "A small picture of a screenshot at the left of a line: a capture from AMS Hand Over Mac's history (type history)."),
        GuideSign(sample: .words("Save ⌘↩", .secondary), meaning: "A grey key inside a button is that button's key: ⌘↩ inside Save saves, esc inside Cancel closes without saving."),
        GuideSign(sample: .words("⌘↩ Force quit", .secondary), meaning: "Key strip on a Quit line: ⌘↩ force quits the app after asking."),
        GuideSign(sample: .symbol("eye.slash", Palette.removed), meaning: "Settings › Removed › Hidden from the bar: lines you hid; Bring back shows one again."),
        GuideSign(sample: .symbol("target", Palette.plans), meaning: "Plum: the focus timer — the Settings page, and a plan's line in the bar (indigo there, like every command)."),
        GuideSign(sample: .words("12:40", Palette.colour(named: "green")), meaning: "Coloured digits beside the rocket while a plan runs: the colour of the step that runs now — green Work, blue Pause, pink Prepare, gold Clean up. Dark orange = a plain timer."),
        GuideSign(sample: .symbol("checkmark", .primary), meaning: "A tick beside a step in the rocket's menu: that step of the plan is done."),
        GuideSign(sample: .symbol("play.fill", .primary), meaning: "▶ beside a step in the rocket's menu: the step that runs now, in its colour."),
        GuideSign(sample: .symbol("play.fill", Palette.plans), meaning: "Round plum ▶ (Start), beside each plan in Settings › Focus timer: runs that plan in the rocket timer and closes Settings."),
        GuideSign(sample: .symbol("plus.square.on.square", Palette.plans), meaning: "Save as new in a plan: what you see becomes a new plan; the plan you opened stays as it was."),
        GuideSign(sample: .symbol("bell.fill", .primary), meaning: "Bell with minutes on a step (e.g. \"5 + 1 min\"): that long before the step ends you hear a soft sound and the voice. A crossed-out bell: no warning. Full dark yellow screen: a step is done."),
        GuideSign(sample: .words("2 this week", Palette.colour(named: "green")), meaning: "Green tick and a number beside a plan: how often you finished it this week, Monday to Sunday."),
        GuideSign(sample: .symbol("line.3.horizontal", .secondary), meaning: "≡ at the left of a step: drag it up or down to change the order."),
        GuideSign(sample: .rocket, meaning: "The rocket in the menu bar (yellow stars, blue window, orange flame): click it for the menu."),
        GuideSign(sample: .symbol("laptopcomputer", Palette.colour(named: "green")), meaning: "A small icon between the rocket and the time in the menu bar: the plan step that runs now (laptop = Work, cup = Pause), in its colour."),
        GuideSign(sample: .words("♪ Waves", .secondary), meaning: "Grey ♪ and a word beside a plan (Spotify, Waves, Rain …): what plays while it runs."),
        GuideSign(sample: .symbol("ipad.landscape", Palette.colour(named: "orange")), meaning: "A small iPad at the lower right of the rocket in the menu bar: the iPad is a screen of this Mac now, extended or mirrored."),
    ]

    /// Newest first. A new version goes at the top.
    static let releases: [Release] = [
        Release(version: "0.50.1", date: "2027-01-01", sections: [
            (heading: "New: search in every long list", items: [
                "Settings › Keys › a key that opens a link or runs an Apple Shortcut: a button opens the list with search on top, ready to type in. Before: a plain list without search.",
                "Settings › Snippets › a snippet's Group, and the speed test comment › Pick (a place): the same searched list. Arrows and ↩ work; esc closes the list.",
                "Settings › Focus timer › Add step: with more than 10 ready-made steps a search box stands on top; ↩ adds the first one found.",
            ]),
            (heading: "Unchanged", items: ["What you choose and what is saved. The rocket menu's Focus timer submenu stays a menu."]),
        ]),
        Release(version: "0.50", date: "2026-12-29", sections: [
            ("New", [
                "Pause the plan: a new line in the rocket's menu while a plan runs. The clock stops, the plan's sound and its Spotify music go quiet, and the digits in the menu bar stand still with a pause mark beside them. The line then reads \"Go on\": the step runs again with exactly what was left of it. A paused plan stays paused over a quit or a restart. Before: only Skip and Stop.",
                "5 more minutes: the line \"5 more minutes for Work\" in the rocket's menu makes the step that runs now 5 minutes longer, as often as you like, up to 600 minutes. Only this run changes; the saved plan keeps its length. The step's warnings come again before its new end.",
                "The rocket's menu shows the plan as one coloured bar under its first line, the same bar as in the plan window: each step as wide as its minutes, the steps already done pale, and an upright mark where the plan is now.",
                "Each coming step says when it starts by the clock: \"Pause · 5 min · 19:44\". The first line says when the whole plan ends: \"Focus block — 4 minutes 53 seconds left · ends 19:54\". While the plan is paused the clock times are left out, because nobody knows when it goes on.",
                "Settings › Focus timer: on the plan that runs now the round button is Stop (a white square) instead of Start. It stops the plan and Settings stays open. ⌘1 … ⌘9 do what the line's round button does, so on the running plan they stop it. Before: Start on a running plan began it again from its first step.",
            ]),
            ("Changed", [
                "Settings › Focus timer: the coloured blocks of the plan that runs show which step it is in. The steps already done are pale, and a step made longer with \"5 more minutes\" is wider.",
                "A paused plan reads \"Paused · 40 min left\" on its line, with two small bars inside its ring.",
                "A line lights up in soft plum under the pointer, to show that a click anywhere on it opens the plan.",
                "The page's first lines now say: \"Click the rocket to pause, add 5 minutes, skip a step or stop.\"",
                "Typing plan in the bar: the line of a paused plan says \"paused\" and its time stands still.",
            ]),
        ]),
        Release(version: "0.49.2", date: "2026-12-29", sections: [
            ("Changed", [
                "Settings › Focus timer, the plan that runs now: a plum ring that fills as the plan goes (a dot at the start, closed at the end). Before: a thin hourglass that pulsed. You picked this look from three pictures.",
                "While a plan runs, its line says how much of the whole plan is left, in plum: \"40 min left\" (from 3 hours on \"3 h 05 left\"). Before: it kept saying \"6 steps · 70 min\". The other plans still show their steps and minutes, and the line shows them again when the plan ends.",
                "Edit is now a round plum button with a pencil on paper, 28 points across, at the end of each line. Before: a thin bare pencil. A click anywhere on the line still opens the plan.",
            ]),
        ]),
        Release(version: "0.49.1", date: "2026-12-29", sections: [
            ("Changed", [
                "Rocket menu while a plan runs: the step that runs now is a full-colour bar across the menu, in the step's colour, with ▶, the step's icon and white bold words (\"Work · 15 min — now\"). The steps already done are grey with their tick. Before: the running step was one line of green bold words among black ones.",
                "Focus timer has a new icon, a target (rings). Before: a small numbered list, which looked like a list and not like a timer. It shows in the rocket's menu, in the Settings list, at the top of the page, in Settings › Removed, and on every plan that has no icon of its own.",
                "Settings › Focus timer: the coloured blocks and \"6 steps · 70 min\" now stand in columns at the right, the same place on every line, with the minutes right-aligned. Before: they followed the plan's name, so every line had them somewhere else, and a long name cut them off (\"8 steps · 90…\").",
                "Running is now an icon: a plum hourglass that pulses on the plan that runs now. Before: a small ▶ and the word \"Running\" (▶ is the Start button's mark). Hold the pointer on it to read \"This plan runs now\".",
                "Edit is now a pencil at the end of each line. Before: the word \"Edit\". A click anywhere on the line still opens the plan.",
            ]),
        ]),
        Release(version: "0.49", date: "2026-12-29", sections: [
            ("New", [
                "Focus plan: a coloured bar above the steps shows the whole plan. Each step is as wide as its minutes, in its colour (Work 30 min wide and green, Pause 5 min narrow and blue). Hold the pointer on a part to read its name and minutes.",
                "Each step says when it starts, counted from the start of the plan: \"at the start\", \"after 35 min\" (from 3 hours on \"after 3 h 05\"). The Steps line also says when the plan would end: \"8 steps · 90 min in all · ends 19:05 if you start now\".",
                "Undo after taking a step out: a line \"Pause taken out\" with an Undo button stays for 6 seconds and puts the step back where it was. Two or more taken out within that time (\"2 steps taken out\") all come back with one Undo.",
                "Right-click a step's ≡ or its number: Copy this step (a copy right below, with its minutes, colour, icon, warnings and comment), Add a step below, Take out.",
                "An Info button at the top right of a plan lists what everything on the page does, in 11 short lines.",
            ]),
            ("Changed", [
                "The words \"Take out\" with a minus at the end of a step are now a bin icon alone. The same in the list of ready-made steps and for the apps of a desk setup. Hold the pointer on it to read \"Take this step out of the list\". Remove at the bottom left keeps its minus: it moves the whole plan to the Removed page.",
                "The comment box under a step shows only when the step has a comment or you click its speech bubble. Before: every step had an empty box, so 8 steps were 16 lines and the list scrolled. Now: 8 steps are 8 lines. A filled speech bubble in the step's colour = this step has a comment.",
                "Each step line has a soft tint of its own colour and a full-colour edge at the left; the step's icon is white on its full colour. Before: plain lines with a pale icon.",
                "A new step shows at once: the list jumps to it, and for an own step the cursor is in its name. Before: it was added at the bottom, out of sight.",
                "Shorter labels: \"Name\" (was \"Name (the bar line is Focus: name)\"), \"Icon\" (was \"Icon (on this page, in the bar and in the rocket's menu)\"), \"Quiet during breaks\" (the rest of that line is gone). The long grey text under the steps, which was cut off with \"…\", is gone too. All of it is behind the Info button.",
                "The page is 740 points wide (was 640), and the list is as tall as its steps up to 400 points (was 380), then it scrolls.",
                "The bell menus are all the same width, so names, start marks and minutes stand in straight columns. A step with three or more warnings says \"3 warnings\" (before: \"1 + 2 + 5 min\"); hold the pointer on it to read which.",
                "A plan that would end after midnight says so: \"ends 00:40 tomorrow\".",
            ]),
        ]),
        Release(version: "0.48.2", date: "2026-12-24", sections: [
            ("Changed", [
                "The rocket in the menu bar takes less room: its place is now as wide as the picture (18 points, was 22). The rocket itself is the same size. Before: 2 empty points on each side, so the gaps beside it looked too wide. While a timer runs, the rocket with its digits is as wide as before.",
            ]),
        ]),
        Release(version: "0.48.1", date: "2026-12-21", sections: [
            ("Changed", [
                "The step-end splash is now ONE full-screen dark yellow screen with sound (it names the next step, e.g. \"Next: Pause, 5 minutes\"). Before: a green screen for the step done, then a second dark yellow screen for the next step. A finished plan also ends with the yellow one.",
            ]),
        ]),
        Release(version: "0.48", date: "2026-12-21", sections: [
            ("New", [
                "Focus timer: a full-screen splash, with sound, when a step ends (green, \"Work is done\") and again when the next one starts (dark yellow, \"Pause starts\"). Click or press any key to close; they also close by themselves (green 8 s, yellow 12 s). The last step ends with the green splash and \"Deep work is finished. Done once this week.\"",
                "Each step can have a comment (optional, in the plan editor under the step). It shows on that step's splash screens.",
                "Several warnings per step: the bell is now a menu where you tick 1, 2, 3, 5, 10 or 15 minutes before the end, any number. Each sounds once, with the voice \"5 minutes left\" or \"One minute left\". Before: one choice, 1 min only.",
                "The rocket menu has Focus timer: start any plan from there, or open All focus plans….",
                "Settings › The bar: a switch to turn the splash screens off (on by default).",
            ]),
            ("Changed", [
                "Before: the plan-finished window was the small green one; now a plan ends with the full-screen green splash (the small window stays for plain timers).",
                "Files from this version are format 10: an older Launch Mate on another Mac drops the new warnings and comments of a step when it saves.",
            ]),
        ]),
        Release(version: "0.47", date: "2026-12-19", sections: [
            ("Changed", [
                "Every date is now written as 2026-12-15 (year-month-day).",
                "Snippets: {date} gives 2026-12-15 (before: 15 Dec 2026); {date:long} and the other styles too; {datetime} gives 2026-12-15 14:30.",
                "Date answers in the bar: \"Tuesday 2026-12-15 · week 51\" (before: Tuesday 15 December 2026); weeks and day counts the same.",
                "Screenshot history: 2026-12-15 14:30 (before: 15 Dec 14:30).",
                "Speed test history and its details: 2026-12-15 14:30.",
                "What's new: every version's date as 2026-12-15.",
            ]),
            ("Not changed", [
                "A snippet with your own pattern, like {date:d MMM}, keeps your pattern.",
                "{time} stays 14:30.",
            ]),
        ]),
        Release(version: "0.46", date: "2026-12-17", sections: [
            ("New", [
                "Recent icons: with the search box empty, the icon pop-up shows the last 16 icons you picked first, then the usual ones. Before: only the usual 30. Recent icons are kept on this Mac.",
                "Links and keys can have an icon of their own: open a link (Settings › Links) or a key (Settings › Keys) and use \"Change icon\" — the same search over all of Apple's icons. Before: a link showed a globe, folder or app sign by its kind, a key the sign of what it opens.",
                "A link's own icon shows in the bar and on the Links page; a key's own icon on the Keys page and on the Hyper card.",
                "\"Plain\" beside Change icon gives the usual icon back.",
            ]),
            ("Not changed", [
                "Links and keys you do not change keep their usual icons.",
                "File format 9: a Launch Mate older than 0.46 on another Mac stops syncing until it is updated.",
            ]),
        ]),
        Release(version: "0.45", date: "2026-12-17", sections: [
            ("New", [
                "Many more icons: the icon pop-up of a focus plan and of each step now has a search box over all of Apple's SF Symbols on this Mac (about 7,000). Type a word such as cup, run, book or heart; Apple's own search words count too (\"coffee\" finds the cup). Before: 30 icons to choose from.",
                "With an empty search box the pop-up shows the 30 usual icons, as before.",
                "The pop-up shows how many icons were found (at most 600 at a time — type more to narrow it).",
            ]),
            ("Not changed", [
                "\"By its name\" still gives a step back the icon from its name. Icons Apple keeps for its own products (iPhone, iCloud) are not offered.",
            ]),
        ]),
        Release(version: "0.44", date: "2026-12-17", sections: [
            ("New", [
                "Ready-made steps: Add step in a focus plan now opens a list — Prepare 5 min orange, Work 25 green, Pause 3 blue, Movement 2 pink, Clean up 5 orange. One click adds that step; the list stays open so you can add several. Before: Add step always added an empty violet step.",
                "\"Own step\" at the bottom of the list still adds an empty step to fill in yourself.",
                "\"Change these steps…\" opens the list to change it: name, minutes and colour of each, Add step, Take out; Cancel or Save. The list is shared through iCloud with your other Macs. Plans you already made keep their own steps.",
                "A Pause (or Break, Rest) added from the list has the one-minute warning on.",
            ]),
            ("Changed", [
                "Step colour: six coloured dots to click, the chosen one with a ring. Before: a menu, where every dot looked green.",
                "Minutes: just the box to type in. Before: the box plus small up and down arrows.",
                "The plan's icon field is gold now. Before: plum, the same as the page.",
                "The colour that follows a typed name: Prepare and Clean up orange (before pink and gold), new: Movement pink with a walking figure; Work green and Pause blue as before. A ready-made step you changed wins: name it and it takes your colour.",
            ]),
            ("Not changed", [
                "Your Deep work plan keeps its steps and colours (Prepare pink, Clean up gold) until you change them.",
                "File format 8: a Launch Mate older than 0.44 on another Mac stops syncing until it is updated.",
            ]),
        ]),
        Release(version: "0.43", date: "2026-12-17", sections: [
            ("New", [
                "Quiet during breaks: while a step named Pause, Break or Rest runs (also \"Short break\" or \"Long pause\"), the plan's sound goes quiet — a background sound stops, Spotify pauses. When the next step begins, the sound comes back (Spotify plays on where it stopped). Before: the sound played through the breaks.",
                "It is on for every plan, also your own. To keep the sound during breaks, open the plan and switch off \"Quiet during breaks\" under Sound while it runs (the switch shows only when the plan has a sound).",
                "A plan that starts with a break starts silent; the sound (or the Spotify playlist) begins with the first step that is not a break.",
                "If Launch Mate is quit during a break, it stays quiet when it starts again and the sound comes back with the next step.",
            ]),
            ("Not changed", [
                "Skip and Stop work as before: Skip into a break goes quiet, Skip out of one brings the sound back; Stop ends the sound.",
            ]),
        ]),
        Release(version: "0.42", date: "2026-12-17", sections: [
            ("New", [
                "Background sounds for each focus plan: open a plan and pick under \"Sound while it runs\": Waves, Rain, White noise, Pink noise or Brown noise. Launch Mate makes them itself — no internet, no Spotify. A slider sets how loud (5 to 100, starts at 40); Listen plays it right there, Stop ends it. The sound starts with the plan and stops when it ends or you stop it. If Launch Mate is quit while a plan runs, the sound comes back when it starts again.",
                "Keys on every list: ⌘1 to ⌘9 on the first nine lines, then ⌥A to ⌥Z on lines 10 to 35 — in the bar and on every Settings list. Each line shows its key in grey. Before: only the bar's first nine lines and snippet search results had keys.",
                "In Settings the key does what a click on the row does: it opens the snippet group (or the search result), link, web search, short name, key or desk setup; on Focus timer it starts the plan; on Removed it brings the thing back; on Permissions it asks for that permission.",
                "Settings pages: ⌃1 to ⌃9 open the first nine pages from anywhere, also while typing (hold ⌃ to see the numbers). ⌘1 to ⌘9 still open pages on pages without a list (The bar, iCloud, Bring over from Alfred, Self-check, How it works, What's new). Before: ⌘1 to ⌘9 always opened pages.",
                "While you type in a text box nothing changes: ⌥ letters still type. In the bar, a ⌥ letter with no line for it types as before (for example ⌥E for an accent).",
                "The keys line under the version now reads \"Esc close · ⌘F search · N new\" and \"⌘1–9 ⌥A–Z line · ⌃1–9 page\" (was \"⌘1–9 page or result · N new\").",
                "Start is now a round plum button with ▶, like an engine start button: it sinks a little when pressed. Before: a flat rectangle with the word Start.",
                "Spotify for each focus plan: open a plan, choose Spotify playlist under \"Sound while it runs\" and paste a link (in Spotify: ⋯ beside the playlist › Share › Copy link to playlist). Each plan can have its own playlist; an album or a song link works too.",
                "When the plan starts, Spotify starts that playlist (it opens Spotify in the background if needed). When the plan ends, or you stop it, Spotify pauses. Before: no music.",
                "Starting a plan with music replaces what Spotify was playing. At the end Launch Mate pauses only music it started for a plan; music you start yourself later is yours.",
                "A short spotify.link address (from the phone) is not taken: copy the link on the Mac, or open it once and copy the long one.",
                "The first time, the Mac asks whether Launch Mate may control Spotify — say OK. If it is not allowed, or Spotify is not on the Mac, a small window says so and the plan runs without music.",
                "No sound in a plan: choose Nothing. A link that is not from Spotify shows a red line, and Save stays grey until it is fixed.",
                "An icon for each plan: open a plan and press Choose an icon and pick one of 24 (brain, laptop, book, pencil, running figure, coffee …). It shows on the Focus timer page, on the plan's line in the bar and at the top of the rocket's menu while it runs. Before: every plan had the same list sign. The first icon in the row means no icon of its own.",
                "The Focus timer page shows a grey ♪ and what plays (Spotify, Waves, Rain …) beside a plan that has a sound.",
                "An icon for each step: in a plan, the small square left of each step's name is its icon. It follows the name as you type — Work a laptop, Pause a cup, Prepare a list, Clean up a box, anything else a timer — until you click it and pick your own (By its name goes back).",
                "While a plan runs, the step's icon shows in the menu bar between the rocket and the time, in the step's colour (the menu bar sign is 13 points wider then). The rocket's menu shows each step with its icon.",
            ]),
            ("Changed", [
                "How it works says Deep work for your plan (was Focus block).",
                "The shared file is format 7 (was 6): an older Launch Mate on another Mac stops writing to it until it gets 0.42, so it cannot drop the icons and music.",
            ]),
        ]),
        Release(version: "0.41", date: "2026-12-17", sections: [
            ("Changed", [
                "Timer plans is now called Focus timer, your pick. Before: \"Timer plans\". The Settings page and its guide part say Focus timer.",
                "A plan's line in the bar says \"Focus: Focus block\". Before: \"Plan: Focus block\". Typing focus finds it; plan still works too.",
                "Buttons: \"New plan\" on the page (was \"New timer plan\"); the bar line is \"New focus plan\". An open plan is headed \"Focus plan\" (was \"Timer plan\").",
                "Settings › Removed lists a removed plan as \"Focus plan\" (was \"Timer plan\").",
                "Your Hyper B key is now called Focus timer (was Timer plans). It does the same: it opens the page. A name you gave it yourself stays.",
                "The example in an empty name box is \"e.g. Deep work\" (was \"e.g. Focus block\").",
            ]),
            ("Not changed", [
                "Your plans, their steps, colours, the weekly count and Hyper B itself work as before. Your plan Focus block keeps its name.",
            ]),
        ]),
        Release(version: "0.40.1", date: "2026-12-17", sections: [
            ("Changed", [
                "Your colours: Work is green, Pause blue, Prepare pink and Clean up gold. Before: Work orange, Pause green, Prepare and Clean up blue. Your Focus block was recoloured for you (if you had not changed its colours yourself).",
                "The colour menu says Pink and Gold (was Magenta and Amber). The order is now Green, Blue, Pink, Gold, Orange, Violet.",
                "Orange is no longer a step colour in Focus block, so dark orange digits beside the rocket again mean a plain timer.",
            ]),
            ("New", [
                "The colour follows the step's name as you type: Work or Focus → green, Pause, Break or Rest → blue, Prepare → pink, Clean up or Tidy → gold. You can still pick another colour; it stays until you change the name again.",
                "A new plan starts with Work 25 green and Pause 5 blue (with the one-minute warning); Add step starts violet until you name it.",
            ]),
        ]),
        Release(version: "0.40", date: "2026-12-17", sections: [
            ("Changed", [
                "Hyper B now opens Settings › Timer plans, so you choose which plan to run. Before (0.39): Hyper B started Focus block at once. Your key was changed for you; it is called \"Timer plans\" in Settings › Keys.",
                "Duplicate is gone from the plan window; Save as new does the same job in one step (below).",
            ]),
            ("New", [
                "Start: every plan in Settings › Timer plans has a plum Start button at its left. It starts that plan in the rocket timer and closes Settings. A click on the rest of the line opens the plan to change it, as before.",
                "Save as new: at the foot of a plan, beside Cancel. What you see in the window becomes a new plan, and the plan you opened stays as it was saved. Give it a new name first; if you keep the same name it is called \"… copy\" (then copy 2, copy 3 …).",
                "Save still keeps your changes in the plan you opened. New timer plan (or N) still makes a plan from scratch.",
            ]),
        ]),
        Release(version: "0.39.1", date: "2026-12-17", sections: [
            ("New", [
                "Duplicate: open a timer plan and press Duplicate at the top right. A copy opens as a new plan, named \"Focus block copy\" (or copy 2, copy 3 … if that name is taken), with all its steps, colours, bells and the voice switch. Change it and press Save — or Cancel, and no copy is made. Before: a new plan always started from two steps, Work and Pause.",
                "Changes you made but did not save in the plan you copy go into the copy, not into that plan.",
            ]),
        ]),
        Release(version: "0.39", date: "2026-12-17", sections: [
            ("New", [
                "Hyper B starts your Focus block at once (Caps Lock + B when Caps Lock is your Hyper key, else ⌃⌥⇧⌘B). Before: you typed plan in the bar. The key is in Settings › Keys, where you can change or remove it. It is added about 20 seconds after the first start, once iCloud is read, and only if Hyper B is free.",
                "Your Focus block from 0.38 gets the warning on both Pauses by itself, if you have not changed its steps.",
                "If a key names a plan that is gone, the bar opens with your plans instead of doing nothing.",
                "The shared file in iCloud is now format 6, so 0.38 on another Mac stops syncing until it gets 0.39 and cannot drop the warnings.",
                "Any plan can have a key: in Settings › Keys choose Web address and type amslaunch://plan/ followed by the plan's name (such as amslaunch://plan/Deep work).",
                "Warnings: each step has a bell menu: tick 1, 2, 3, 5, 10 or 15 minutes before the end; each plays a soft sound and a voice once. A comment line under the step shows on the splash screens: dark yellow full screen when a step ends, naming the next step (switch in Settings › The bar). Rocket menu › Focus timer starts a plan. It is on for both Pauses in Focus block; every other step starts with it off.",
                "The warning comes once per step, and only for steps longer than one minute (the bell is greyed out on a 1-minute step). The plan's voice switch also silences the words (the sound stays).",
                "Weekly count: every finished plan is counted (also when you skipped its last step; a stopped plan does not count). Settings › Timer plans shows a green tick with \"2 this week\", the bar line starts with \"Done 2 times this week\", the rocket's menu says it beside the time left, and the finished window adds \"Done 2 times this week.\"",
                "Weeks run Monday to Sunday. The count is kept on this Mac only (each Mac counts its own), for 60 days.",
            ]),
            ("Changed", [
                "The timer plan window is wider (640 points, was 560) to fit the bell button.",
            ]),
        ]),
        Release(version: "0.38", date: "2026-12-17", sections: [
            ("New", [
                "Timer plans: steps that run one after another in the rocket timer, such as Prepare 5, Work 25, Pause 5, Work 25, Pause 5, Clean up 5. Before: the timer ran one length only.",
                "A new Settings page, Timer plans (plum), lists your plans; New timer plan or N makes one, a click edits one, with Cancel and Save.",
                "Each step has a name, minutes (1 to 600) and a colour: orange, green, blue, violet, magenta or amber. Drag ≡ to change the order; Add step and Take out add and remove steps.",
                "Your first plan, Focus block (70 minutes, six steps), is already there.",
                "Type plan, or a plan's name, in the bar: each plan is a line \"Plan: name\" with its steps; Return starts it, ⌘↩ opens it in Settings.",
                "While a plan runs, the rocket shows the time left of the step that runs, in that step's colour. The width of the timer in the menu bar stays the same.",
                "When a step ends, the next one starts by itself: the Glass sound plays and a voice says it, such as \"Work, 25 minutes\". A switch in each plan turns the voice off; Settings › The bar › Speak my own words turns all voices off.",
                "Click the rocket: the plan's name and time left, every step (a tick for done, ▶ for the one now, in its colour), Skip to the next step and Stop the plan.",
                "Type plan, skip, stop or timer in the bar for the same two lines: the step now with its time left (Return skips) and Stop the plan.",
                "At the end the big green window shows, as for a timer, with \"Focus block is done — all 6 steps.\"",
                "A running plan survives a quit or a restart; after sleep it catches up by the clock. A plan that ended while the app was closed (less than 12 hours ago) shows the finished window with the time it ended.",
                "Plans follow you to your other Mac through iCloud. Removed plans wait in Settings › Removed.",
            ]),
            ("Changed", [
                "One plan runs at a time: starting another replaces it, and the bar says \"Plan replaced\". A plain timer can run beside a plan; the rocket then shows the plan.",
                "The Settings pages after Desk setups move one down, so ⌘7 is now Timer plans and The bar is ⌘8 (was ⌘7), iCloud ⌘9 (was ⌘8).",
                "The shared file in iCloud is now format 5. An older Launch Mate on another Mac stops syncing until it gets 0.38 too, so it cannot drop your plans.",
            ]),
        ]),
        Release(version: "0.37.1", date: "2026-12-17", sections: [
            ("Changed", [
                "Snippet search: the keys ⌘1 to ⌘9 now stand at the left of each result, before its coloured dot. Before (0.37): at the far right, away from the name.",
            ]),
        ]),
        Release(version: "0.37", date: "2026-12-17", sections: [
            ("New", [
                "Settings › Snippets: while you search, ⌘1 to ⌘9 open the first nine results. Before: you had to click a result with the mouse.",
                "Each of the first nine results shows its key, ⌘1 to ⌘9, in grey at the right of its line. From the tenth on, click as before.",
                "The key opens the same window as a click: the snippet window with Cancel and Save.",
                "Works with the cursor still in the search box: type, then press ⌘2.",
                "A number past the last result does nothing.",
            ]),
            ("Changed", [
                "While the snippet search has words in it, ⌘1 to ⌘9 no longer switch pages, and the page numbers beside the page names stay hidden when you hold ⌘. Empty the search box and they switch pages again, as before.",
                "The small grey keys line under the version now reads \"⌘1–9 page or result\" (was \"⌘1–9 pages\").",
            ]),
        ]),
        Release(version: "0.36", date: "2026-12-16", sections: [
            ("New", [
                "A red line in the snippet window when your keyword starts with the keyword of another snippet. Example: xat exists and you type xat2 — the line says \"xat2 can never fire: “Archive this” (xat) fires first while you type.\" Before: no warning; the snippet was saved and then never worked.",
                "The other way round is caught too: xat exists and you type xa — \"xa would fire first, so “Archive this” (xat) could never fire.\"",
                "Under the red line stand the same orange buttons as in 0.35: up to three free keywords, click one to use it.",
                "Save does nothing while the red line shows, like with a keyword that is already used.",
                "Only snippets that expand while typing count. A snippet that is only for the bar never fires by itself, so it gets no red line.",
                "A group that is switched off still counts, so nothing breaks on the day you switch it on.",
                "Snippets you already have are left alone: an older snippet with such a keyword still opens and saves as long as you do not change its keyword, its group or its switch. The red line shows there too, so you see why it never fired.",
            ]),
        ]),
        Release(version: "0.35", date: "2026-12-16", sections: [
            ("New", [
                "When the keyword you type for a snippet is already used, the snippet window now offers up to three free keywords close to yours. Before: only the red line \"… is already used by …\", and you had to think of another word yourself.",
                "They stand under the red line as orange buttons, after the words \"Free instead, click one:\". A click puts that keyword in the Keyword box; the red line goes and Save works.",
                "Example: xat is taken, your snippet is named \"Can we archive this?\" — the app offers xxat, xac and xaw (letters from the snippet's name).",
                "A suggestion never starts with a keyword another snippet has, because that other snippet would fire first while you type.",
                "The older snippet is not touched: it keeps its keyword.",
            ]),
        ]),
        Release(version: "0.34", date: "2026-12-16", sections: [
            ("Changed", [
                "Every edit window in Settings now has colour, like the snippet window in 0.33. Before: grey labels. Now: each field has its own coloured square icon and a label in the same colour.",
                "Group: Name violet, Colour pink, Typed before blue, Typed after indigo.",
                "Link: Name violet, Short name orange, Web address blue, Say when done green.",
                "Web search: Name violet, Short word orange, Address blue, Say when done green.",
                "Short name: App indigo, Short name orange.",
                "Key: What it opens blue (the app, link or folder list now sits under it), Say when done green, Its key sky.",
                "Desk setup: Name violet, iPad sky, Side indigo, Brightness amber, Apps to open indigo. Before: these four icons were all the same desk colour and had no square.",
                "The coloured squares are larger: 38 points (were 30 in 0.33), so each one reaches from the top of its label to the bottom of its box and lines up with it.",
                "One icon and colour means one kind of field in every window: violet Aa = a name, orange key = a word you type, green speaker = spoken words.",
            ]),
        ]),
        Release(version: "0.33", date: "2026-12-16", sections: [
            ("New", [
                "Save has its own key: ⌘↩. It shows in grey inside the Save button of every sheet in Settings (snippet, link, web search, short name, key, desk setup, group). It works anywhere on the sheet, also while you type in the text box, where ↩ alone makes a new line.",
                "Cancel shows its key too: esc, in grey inside the button.",
                "Plain ↩ in a one-line box still saves, as before.",
            ]),
            ("Changed", [
                "The snippet window has colour. Before: grey labels and no icons. Now: every field has its own coloured square icon and a label in the same colour — Name violet, Keyword orange, Group in the group's own colour, Say when done green, Text magenta.",
                "The text box has a magenta frame (was grey), the Expands while typing switch is green.",
                "The five insert buttons each have their own colour: Date blue, Time orange, Clipboard olive, Cursor violet, Ask for… coral.",
                "\"Cursor here\" is now called \"Cursor\", so the word fits in its button (it was cut to \"Cursor h…\").",
                "The grey line \"⌘↩ Save · Esc Cancel\" under the text box is gone (1 line fewer): the keys are inside their buttons now.",
            ]),
        ]),
        Release(version: "0.32", date: "2026-12-11", sections: [
            ("New", [
                "In Settings, press N to make something new on the page you are on. Before: you clicked the coloured New button. Now: N opens the same sheet — New snippet on Snippets, New link on Links, New web search, New short name, New key, New desk setup.",
                "⌘N does the same, also while the cursor is in a search box (there a plain N just types the letter).",
                "Hover over a New button and it names its keys.",
                "The grey keys line under the version is now two lines: \"Esc close · ⌘F search\" and \"⌘1–9 pages · N new\".",
            ]),
        ]),
        Release(version: "0.31", date: "2026-12-11", sections: [
            ("New", [
                "In Settings, ⌘1 to ⌘9 jump to the first nine pages: ⌘1 Snippets, ⌘2 Links, ⌘3 Web searches, ⌘4 Short names, ⌘5 Keys, ⌘6 Desk setups, ⌘7 The bar, ⌘8 iCloud, ⌘9 Bring over from Alfred.",
                "Hold ⌘ and each of those pages shows its number beside its name.",
                "The line under the version now reads \"Esc close · ⌘F search · ⌘1–9 pages\".",
            ]),
        ]),
        Release(version: "0.30.2", date: "2026-12-11", sections: [
            ("Changed", [
                "\"Use how the windows are now\" also adds every open app that has a window. Before: it only remembered the apps you had added first. Now: arrange your windows, press it once, and all open apps join the setup in their places; Take out the ones you don't want.",
                "Launch Mate itself and hidden apps are never added.",
                "The button now also shows in a new, empty setup; the note under it says how many were remembered and added.",
            ]),
        ]),
        Release(version: "0.30.1", date: "2026-12-11", sections: [
            ("Changed", [
                "Launch Mate itself is never part of a desk setup. Before: it was in the Add app list like any app. Now: it is not offered, and \"Use how the windows are now\" never takes its window, even when its Settings window is open.",
            ]),
        ]),
        Release(version: "0.30", date: "2026-12-11", sections: [
            ("New", [
                "Each app in a desk setup has a new menu, Place. Choices: Where it opens, Full screen, Left half, Right half, Left third, Right two thirds, As you placed it. Before: apps opened wherever they wanted. Now: each one lands in its place.",
                "Place works on the Mac screen. For apps set to the iPad it works on the iPad screen.",
                "The sizes use the part of the screen you can really use: below the menu bar and beside the Dock.",
                "New button in the desk setup page: Use how the windows are now. Arrange the windows by hand, then press it.",
                "For every app of the setup that is open, Launch Mate remembers where its window is and on which screen (Mac or iPad). Its Place becomes As you placed it.",
                "The place is kept as parts of the screen, so it also fits a different screen size.",
                "Apps that are not open are left as they were. The page says which ones.",
                "The button needs the Accessibility permission (Settings › Permissions).",
                "When the desk runs, each app with a place, or on the iPad, gets up to 10 seconds to show its window. Then all its windows are put in their place.",
            ]),
            ("Changed", [
                "The summary line of a desk setup also says how many apps are placed. Before: \"iPad extended, right · 3 apps (1 on the iPad)\". Now: \"iPad extended, right · 3 apps (1 on the iPad, 2 placed)\".",
                "Your old desk setups work as before: every app starts on Where it opens.",
                "The shared iCloud file is still format 4.",
            ]),
        ]),
        Release(version: "0.29.1", date: "2026-12-11", sections: [
            ("Fixed", [
                "A desk setup with \"Extended screen\" left the iPad mirroring. Before: when the iPad was mirroring, Launch Mate could not find its screen, so it never stopped the mirroring. Now: it finds the iPad's screen and makes it a second screen, on the side you chose.",
                "If macOS turns mirroring back on by itself just after the iPad connects, Launch Mate looks again 1.5 seconds later and stops it (desk setups and ipadext).",
            ]),
        ]),
        Release(version: "0.29", date: "2026-12-11", sections: [
            ("New", [
                "Type ipadmirror and press Return: the iPad shows the Mac's own screen. It is connected first if needed. Before: only an extra screen was possible. Now: the same picture on both.",
                "Type ipadwin and press Return: the window of the app you were in moves to the iPad. If it is bigger than the iPad it is made smaller to fit. If the iPad is off or only mirroring, it becomes an extended screen first. Before: you dragged the window over by hand.",
                "Type ipadleft or ipadright: the iPad screen sits left or right of the Mac, and the mouse crosses over that edge. If the iPad is off, it is switched on first as an extended screen.",
                "A small iPad sign at the lower right of the rocket in the menu bar shows that the iPad is a screen of this Mac now, extended or mirrored. The menu bar does not get wider.",
                "Type bright 40 (also bri 40 or brightness 40 %): the line says \"Mac screen brightness 40 %\" and Return sets it. Typing bright alone shows 25, 50, 75 and 100 %. Only the Mac's own screen changes, never the iPad or other screens.",
                "New Settings page Desk setups. Each setup has a name, the iPad (Leave as it is, Extended screen, Shows the Mac screen, Off), the side (Leave as it is, Left of the Mac, Right of the Mac; only for Extended screen), the brightness (a switch and a slider; off leaves it alone) and apps (+ Add app).",
                "Each app in a setup opens on the Mac screen or on the iPad. The iPad choice works only with Extended screen.",
                "Type desk: one line per setup, \"Desk: <name>\", with a summary such as \"iPad extended, right · brightness 60 % · 3 apps (1 on the iPad)\". The line \"New desk setup\" opens the page.",
                "Return runs a setup in order: the iPad, the side, the brightness, the apps, then the windows of the iPad apps move over. Each app gets up to 10 seconds to show its window.",
                "The bar says \"Setting up Desk: Work…\", then \"Desk: Work is ready\", or in amber the step that did not work.",
                "Update Launch Mate on your other Mac too: an older one stops syncing with this file until it is 0.29.",
                "Desk setups follow you to your other Mac through iCloud, like snippets. Remove puts one on the Removed page, and Bring back returns it.",
            ]),
            ("Changed", [
                "ipadext also ends mirroring. Before: it did nothing if the iPad was already connected. Now: a mirrored iPad goes back to being an extended screen.",
                "The shared iCloud file is now format 4. Before: format 3. Now: an older Launch Mate leaves a format 4 file alone instead of changing it.",
            ]),
        ]),
        Release(version: "0.28", date: "2026-12-11", sections: [
            ("New", [
                "Type ipadext and press Return: the iPad near this Mac becomes an extended screen (Sidecar). Before: System Settings › Displays, or Control Centre › Screen Mirroring. Now: one line in the bar.",
                "Type ipadoff and press Return: the iPad is an iPad again.",
                "Typing ipad or sidecar finds both lines.",
                "The bar says what happened: \"iPad mini is your second screen\", or in amber why not (for example no iPad found — it must be awake, near, with Wi-Fi and Bluetooth on).",
            ]),
        ]),
        Release(version: "0.27.2", date: "2026-12-10", sections: [
            ("Fixed", [
                "Hyper keys were very slow. Before: the app first did the key's job and wrote a note to the disk, and the whole keyboard waited for that. Now: the key is let go at once and the job runs a moment later.",
            ]),
        ]),
        Release(version: "0.27.1", date: "2026-12-09", sections: [
            ("Changed", [
                "The tiny star above the timer numbers sits a little lower. Before: right at the top edge of the menu bar. Now: 1.5 points lower, closer to the numbers; the numbers did not move.",
            ]),
        ]),
        Release(version: "0.27", date: "2026-12-09", sections: [
            ("New", [
                "Stars above the numbers. Before (0.26.1): one star, on the rocket. Now: also a tiny star twinkles just above the timer numbers, at a random place, every 2 to 5 seconds (in the last 10 seconds, almost all the time, in yellow). The timer is no wider: still about 45 points.",
                "The Sparkles switch in Settings › The bar turns both stars off.",
                "How it works: the timer line names the new star. Signs in this app: no new sign.",
            ]),
        ]),
        Release(version: "0.26.1", date: "2026-12-09", sections: [
            ("Fixed", [
                "Timer numbers vanished when a star was due, and no star showed. Before (0.25–0.26): the star made the text wider than its space, so the Mac hid all of it. Now: the star is drawn on the rocket, and the space is measured from the numbers so nothing is cut.",
                "The star now twinkles on the rocket's top-right corner, not beside the numbers, so the timer is only as wide as its numbers (about 45 points; 0.26 needed up to 52, and the first fix even more). Last 10 seconds: a slightly bigger yellow star, about every 1.2 seconds.",
            ]),
        ]),
        Release(version: "0.26", date: "2026-12-09", sections: [
            ("Changed", [
                "Timer colour. Before (0.25): yellow, hard to see on a light menu bar. Now: dark orange by day, a brighter orange at night.",
                "Last 10 seconds. Before: the star came every 3 to 7 seconds until the end. Now: in the last 10 seconds it comes about every second, 1.4 times bigger and bright yellow.",
            ]),
            ("New", [
                "Switch Settings › The bar › \"Sparkles beside the timer in the menu bar\" (on to begin with). Off = numbers only, no stars.",
                "How it works: the timer line now names the colour, the last 10 seconds and the switch. Signs in this app: no new sign.",
            ]),
        ]),
        Release(version: "0.25", date: "2026-12-09", sections: [
            ("Changed", [
                "Timer numbers in the menu bar. Before: 11-point numbers in the menu bar's own colour, 56 points wide (76 with hours). Now: 9-point yellow numbers, 52 points wide (70 with hours), so they take less room and shine a bit.",
                "Sparkles. Before: only the rocket's flame moved. Now: about every 5 seconds (at random, 3 to 7 s) a small yellow star twinkles beside the numbers for under a second, at a random height and size.",
                "How it works: the part with timers has one new line. Signs in this app: no new sign.",
            ]),
        ]),
        Release(version: "0.24", date: "2026-12-09", sections: [
            ("New", [
                "Spoken confirmation in your own words. Before: a snippet, link, web search or key worked silently. Now: each one has a new box \"Say when done (empty = silent)\". Write a word there, such as \"Bank\" for your Swedbank link, and the Mac says it aloud when it is done. Leave it empty and nothing is said. You choose the words, so nothing private is said in public.",
                "One switch for all of it: Settings › The bar › \"Speak my own words when a snippet, link, search or key is done\" (on to begin with). Off = silent everywhere, your words stay kept.",
                "A search box on the Links page (\"Search links\") and on the Web searches page (\"Search web searches\"), like the one on the Snippets page. Before: no search on those two pages. It finds the name, short word, address and spoken words.",
            ]),
            ("Changed", [
                "A key that opens a link: if the key has its own words, those are said; if not, the link's words are said (never both).",
                "Your words travel through iCloud with the rest. An older Launch Mate on another Mac may drop them when it saves that thing — update both Macs.",
                "How it works: the part \"Snippets\" has one new line about Say when done (one line more). Signs in this app: no new sign.",
            ]),
        ]),
        Release(version: "0.23", date: "2026-12-09", sections: [
            ("New", [
                "An Options button on the Snippets page. Before: Off in apps…, the Backspace switch and the grey Alfred note stood loose on the page, in the top row and in a block of 3 small lines under it. Now: one button, Options, opens a small panel that holds all three: Off in apps…, the switch \"Backspace right after a snippet brings the keyword back\" (still on to begin with) and the grey Alfred note. The red warning \"Alfred is expanding snippets too — words vanish…\" stays on the page itself when it applies, because it is a real problem.",
            ]),
            ("Changed", [
                "The right panel of Settings at night. Before: it was the same black as a dark app behind the window, so the window seemed to have no edge. Now: it is a lighter grey (about 17 % white, before 12 %), lighter than the black but darker than the two lists at its left. By day nothing changed: it stays white.",
                "A calmer Snippets page. Before: the page was very busy. Now: it reads like a page, in six steps (the points below, grouped in Changed). Nothing else changed: the bar, the keys and your data are the same.",
                "The top row. Before: the title and 3 buttons (Off in apps…, Edit group, New snippet), then 3 lines of small text, and a keys line above everything. Now: the title \"Snippets\", one button \"Options\" and the main button \"New snippet\". Nothing else is in that row (2 buttons now, 3 before).",
                "The search. Before: \"Search all snippets\" stood in a field with a yellow frame. Now: it stands right under the title, in a quiet grey outline, with no yellow frame.",
                "The list of groups. Before: each group showed its name, a number and a yellow on/off switch (6 switches for 6 groups). Now: name and number only, no switches (0 now, 6 before). A group that is switched off is grey and says \"off\" instead of its number.",
                "Switching a group on or off. Before: the yellow switch in the list. Now: the group's own page (Edit group) has a switch \"On\".",
                "The heading of the snippet list. Before: no heading; Edit group was a button in the top row. Now: the list on the right starts with the group's name and, at its right, \"Edit group\". While you search, the heading says \"Results\" instead.",
                "The keys line. Before: a line with a keyboard symbol at the top of every Settings page: \"Esc or ⌘W: close · ⌘F: search snippets · ⌘, in the bar: the chosen line's page\". Now: it stands at the bottom left under the version, short: \"Esc close · ⌘F search\" (it replaces the line \"Esc or ⌘W: close this window\"). ⌘W still closes the window; the ⌘, rule stays in How it works.",
                "How it works: the part \"Snippets\" says where the group switch and the Backspace switch are now and has one new line about Options (7 lines now, 6 before); the part \"Bring over from Alfred\" says to switch On in Edit group; the part \"The bar\" mentions the small line under the version. Signs in this app has one new sign, the grey word \"off\" on a group, and the ⌘W sign names the new line.",
            ]),
        ]),
        Release(version: "0.22", date: "2026-12-09", sections: [
            ("New", [
                "Find a screenshot by the text in it. Before: typing hist listed the newest 40 screenshots and you had to look through the little pictures yourself. Now: type hist, a space and one or more words, such as hist mail or hist invoice 2026 (history mail, screenshots mail and screenshot mail work too), and the bar lists only the screenshots that have all your words written in the picture. The start word needs at least 4 letters of history (hist, histo and so on); his mail does not search screenshots.",
                "Capital letters and accents do not matter, and a word fits inside a longer word. Before: nothing to match. Now: mail finds Mailbox and email.",
                "Launch Mate reads the words in each picture itself, with the Mac's own text recognition, in English, Swedish and German. It all happens on this Mac; nothing is sent anywhere. Each picture is read once, about a third of a second each, and the words are remembered in the file shot-text.json in the folder AMS Launch Mate inside Application Support. A picture whose marks changed is read again; a picture that left the folder is forgotten.",
                "The reading starts when you type hist, so it is usually finished before you type a word. While pictures are still being read, one grey line at the end says \"Reading the screenshots… 12 of 40\" and the list fills in by itself.",
                "A found line has the small picture, the title \"Screenshot\" and a grey detail with the time and the words around the hit, about 60 characters, such as \"Today 07:12 · …your order from Mailbox has shipped…\". Found lines come first in the bar, newest first.",
                "Keys on a found line are the same as on every screenshot line: ↩ copies the picture, ⌘↩ opens it in Hand Over with its marks still changeable, ⌘Y looks at it big, ⌃↩ sends it to the iPhone, ⌥↩ copies its path.",
                "Nothing found: one grey line says No screenshot with \"mail\" in it, with your words in the quotes.",
                "It works with AMS Hand Over Mac 0.24 as it is installed now; Hand Over itself did not change.",
            ]),
            ("Changed", [
                "The word at the right of a screenshot line. Before: it said \"Open\", although ↩ copies the picture. Now: it says \"Copy\". The lines \"No screenshots yet\" and \"No screenshot with … in it\" no longer say \"Copy\" and ↩ does nothing on them (before: ↩ copied the sentence).",
                "How it works: the part \"Screenshot history\" has one new line about adding a word, such as hist mail (7 lines now, 6 before). Signs in this app has no new sign.",
                "Not in the demo copy.",
            ]),
        ]),
        Release(version: "0.21", date: "2026-12-09", sections: [
            ("New", [
                "Screenshot history in the bar. Before: the screenshots AMS Hand Over Mac took could only be found in its own window or in Finder. Now: type history (any start of it from 3 letters, such as hist), or screenshots, or screenshot history, and the bar lists the newest captures, up to 40, newest first. Each line has a small picture of the screenshot, the title \"Screenshot\" and a grey detail such as \"Today 07:12 · Pictures › Hand Over history\". The preview beside the list shows the picture.",
                "Keys on a screenshot line. ↩ copies the picture (the bar closes; paste with ⌘V). ⌘↩ opens it in AMS Hand Over Mac with its marks still changeable. ⌘Y looks at it big. ⌃↩ sends it to the iPhone. ⌥↩ copies its path.",
                "Order. Typed in full (history) the screenshot lines come first; a shorter start such as his puts them after lines that fit better.",
                "Nothing there yet: one line says \"No screenshots yet — AMS Hand Over Mac 0.24 keeps them in Pictures › Hand Over history\".",
                "This needs AMS Hand Over Mac 0.24 or newer: that version copies each capture at once and keeps the history folder.",
            ]),
            ("Fixed", [
                "Settings › Snippets never showed the first row of its list. Before: a group said 2 snippets but showed only one (My snippets showed only \"AMS Financial Steward\"; the hidden one was \"Screenshot\"); searching scre showed 2 of 3 matches, and searching scree, whose only match is Screenshot, looked empty. Now: every row shows, and the list starts at the top whenever you change the group or the search.",
            ]),
            ("Changed", [
                "How it works has a new part, \"Screenshot history\" (6 lines, no picture yet). Signs in this app has one new sign: the small picture of a screenshot on a history line.",
            ]),
        ]),
        Release(version: "0.20", date: "2026-12-08", sections: [
            ("New", [
                "Esc closes Settings. Before: only ⌘W (since 0.19.1) or the red window button closed the Settings window; Esc did nothing. Now: Esc closes it too. Esc still only cancels while you are recording a key, and while an edit page is open it is still Cancel. The Speed window is not closed by Esc.",
                "⌘F in Settings jumps to the snippet search. Before: no key; you had to click into the field \"Search all snippets\". Now: ⌘F anywhere in Settings opens the Snippets page (if another page shows) and puts the cursor in its search field.",
                "⌘, in the bar opens the page that fits the chosen line. Before: ⌘, always opened Settings on the page it showed last. Now: a snippet line opens the Snippets page with that snippet's group chosen; a link line opens Links; a web search line opens Web searches. Any other line (apps, commands, answers, files) opens the page shown last, as before. The small \"⌘, Settings\" gear at the right of the key strip does the same.",
                "A keys line at the top of every Settings page. Before: nothing said which keys work in Settings. Now: a small grey line with a keyboard symbol reads \"Esc or ⌘W: close  ·  ⌘F: search snippets  ·  ⌘, in the bar: the chosen line's page\".",
            ]),
            ("Changed", [
                "The grey line under the version at the bottom of the Settings list. Before: \"⌘W: close this window\". Now: \"Esc or ⌘W: close this window\".",
                "How it works: the part \"The bar\" says that ⌘, opens the page that fits the chosen line, and has one new line about Esc, ⌘W and ⌘F in Settings (9 lines now, 8 before). Signs in this app has two new signs, Esc and ⌘F, and the ⌘, and ⌘W signs say what they do now.",
            ]),
        ]),
        Release(version: "0.19.2", date: "2026-12-08", sections: [
            ("Fixed", [
                "A Hyper key that starts a Hand Over capture now keeps an open pop-up menu in the picture. Before: Hyper A (capture area), Hyper W (capture window) and Hyper T (read text) opened the amshandover://capture/… link the normal way, which brought AMS Hand Over Mac to the front — and bringing an app to the front closes any open pop-up menu, so it was gone before the screen froze. ⌃⌥Q in HandOver itself never had this. Now: these links open behind, HandOver stays in the back, the screen freezes with the pop-up still open, exactly like ⌃⌥Q. Other links (web pages, amshandover://open, other apps) open as before.",
            ]),
        ]),
        Release(version: "0.19.1", date: "2026-12-08", sections: [
            ("New", [
                "A hint for closing Settings. Before: the Settings window showed only the grey version line (\"Version 0.19 (36)\") at the bottom of its left list, and nothing on the screen said which key closes the window. Now: a second small grey line, \"⌘W: close this window\", stands right under the version. It is under the version, not beside it, because both on one line need about 235 points and the list is only 200 points wide.",
                "⌘W is now handled by the app itself. Before: closing a window with ⌘W leaned on the Mac's standard menu, which a menu-bar app never shows. Now: the app itself closes its Settings window and its Speed window on ⌘W. A page with Cancel and Save that lies on top is left alone, and so is the bar.",
            ]),
            ("Changed", [
                "The picture for \"Hand Over and the iPhone\" is back in How it works, day and night. Before: since 0.19 that part had no picture, because the AMS Hand Over Mac on this Mac was 0.19 and all its lines showed in amber. Now: the picture was taken again with AMS Hand Over Mac 0.21.1 (24) installed: it shows the bar after typing hand over, with the six Hand Over lines and no amber. That part also has one new first line: \"Type hand over or capture for its six lines; ↩ starts a capture or opens the app.\" (4 lines now, 3 before).",
                "Signs in this app has one new sign: ⌘W, which closes the Settings window.",
            ]),
        ]),
        Release(version: "0.19", date: "2026-12-08", sections: [
            ("New", [
                "Weeks and dates. Before: the bar knew sums, units, money and time zones, but not the calendar. Now: week gives \"Week 50 · Mon 7 Dec – Sun 13 Dec\"; w12, week 12, vecka 12, v 12 and v12 give the week with its year (\"Week 12 · Mon 16 Mar – Sun 22 Mar 2026\"), and week 12 2027 picks the year. A date (24 dec, 24/12, 2026-12-24, 24.12.2026, 24 december 2026) gives \"Thursday 24 December 2026 · week 52 · in 16 days\" (or \"today\", or \"37 days ago\"). days until 24 dec gives \"16 days\" with the two dates in grey; days to, days since and days between work too. Sums: today + 6 weeks, 24 dec + 10 days, 15 mar - 3 months. Swedish and German words work as well. A slash date needs a two-digit day and month (10/2 stays the sum 5), and a dotted date needs the year. Every old answer is unchanged.",
                "Time zones by city. Before: only the cities on the short list. Now: every time zone the Mac knows, by its city: 15:30 in Kuala Lumpur gives \"22:30 Kuala Lumpur\", and Ho Chi Minh and Dar es Salaam work too.",
                "Translate in the bar. Before: no translation. Now: type sv, en or de first, a space and your words: sv thank you gives \"tack\", with \"English → Swedish\" in grey. Return copies it (\"↩ Copy the translation\"). \"Translating…\" shows meanwhile. Words already in that language stay as they are, with \"Already Swedish\". The Mac does the translating itself. If the language is not downloaded, an amber line with a triangle says \"Swedish is not downloaded for translation\" and where to get it; Return opens Language & Region. If the Mac cannot translate the words: amber \"The Mac could not translate that\" and grey \"Try other words\". The first word must be exactly sv, en or de in small letters.",
                "Send a file to the iPhone. Before: a file went to the iPhone only from AMS Hand Over Mac itself. Now: ⌃↩ on a file line sends it through Hand Over, the bar stays out of the way, and a green tick says \"Sent to the iPhone\" for a moment. The key strip shows \"⌃↩ To iPhone\" only when Hand Over is installed; on a folder, or with no Hand Over, ⌃↩ just beeps. In the collection, a new line \"Send all 2 to the iPhone\" (for one file: \"Send it to the iPhone\") stands after \"Copy the paths\", with grey \"Through AMS Hand Over Mac\" or \"1 folder is left out\".",
                "What the iPhone sent. Before: no way to see it in the bar. Now: type received, from iphone, handed over or rec (3 letters or more) and the newest files in Downloads › Hand Over appear, with a detail such as \"Today 14:05 · Downloads › Hand Over\", \"Yesterday 09:10 · …\" or \"6 Dec 14:05 · …\". The whole word ranks first; the 3-letter start comes after better matches. With nothing there: grey \"Nothing received from the iPhone yet (Downloads › Hand Over)\".",
                "Add to PARAGON. Before: nothing. Now: type todo, task or td and your words, such as todo buy milk, to get the line \"Add to PARAGON: buy milk\" with grey \"Goes to PARAGON's inbox\". Return sends it without bringing PARAGON forward, and a green tick says \"Sent to PARAGON\". Typing todo alone shows a hint: \"todo, then what to do — it goes to PARAGON's inbox\". If PARAGON is not on this Mac, the line says so in amber and Return beeps.",
                "Quit an app from the bar. Before: only \"Quit all apps\". Now: quit lists the apps that are open in the Dock, the ones you used last first; quit saf gives \"Quit Safari\". Never Launch Mate or Finder. The key strip says \"↩ Quit · ⌘↩ Force quit\"; ⌘↩ asks \"Force quit Safari?\" with \"Unsaved changes are lost.\" and the buttons Cancel and Force quit.",
                "Restart, shut down, log out, eject, mute. Before: only Sleep, Lock and the few older commands. Now: \"Restart the Mac\" and \"Shut down the Mac\" (grey \"The Mac asks first, with a countdown\"), \"Log out\" (\"The Mac asks first\"), and \"Eject all disks\" (\"External disks and disk images\"), which says \"Ejected 2 disks\", \"No disks to eject\" or, in amber, \"Could not eject <name> — it is in use\". One line, \"Mute\" or \"Unmute\", follows the Mac's sound, and flashes \"Muted\" or \"Unmuted\"; it is also found by sound, volume, silence, audio and quiet.",
                "Bluetooth from the bar. Before: only the battery lines. Now: connect air gives \"Connect AirPods Pro\" (or \"Disconnect …\"); connect or disconnect alone list the paired devices. A grey \"Connecting…\" turns into a green \"Connected\", or an amber \"Could not connect — is it switched on and near?\" after at most 10 seconds. The Mac asks for the Bluetooth permission the first time.",
                "Timers are kept. Before: a timer lived only while the app ran, and quitting ended it. Now: they are saved, and a timer that ended less than 12 hours ago while the app was closed shows the finished window with \"It ended at 14:05, while AMS Launch Mate was closed.\" (only the latest one; older ones are dropped).",
                "Hide a line. Before: an app, command or Shortcut you never use stayed in the list. Now: ⌃⌫ on it hides it, a note says \"Hidden — bring it back in Settings › Removed\", and the key strip shows \"⌃⌫ Hide\". It works on apps, commands, System Settings pages, CleanShot lines and Apple Shortcuts, never on Launch Mate's own settings line. Settings › Removed has a new section \"Hidden from the bar\" (kind, name, Bring back) at the top.",
                "The last text. Before: the field was empty each time. Now: with the field empty, ↑ (or ⇧Tab) before any other arrow brings back the last words you typed, kept when you pick or press Esc. At the right end of the field, a grey \"↑ last: invoice 2026\" (cut after 24 letters with \"…\") stands where \"⌘ ⌘\" was. It does not show in the snippet picker or in the list of last files.",
                "Find a snippet by its words. Before: only the name and keyword found a snippet. Now: 3 letters or more also find a snippet by words inside its text, but only when nothing else matched, and always below any name or keyword match.",
                "Backspace undoes a snippet. Before: a keyword that turned into text could only be undone with ⌘Z. Now: a plain Backspace right after it brings the keyword back, and it does not expand again. It works only for plain keywords (no {cursor} or {ask}) and only as the very next key. Settings › Snippets has the switch \"Backspace right after a snippet brings the keyword back\", on to begin with.",
                "CleanShot switch. Before: the CleanShot lines always showed when CleanShot X was installed. Now: Settings › The bar has \"Show the CleanShot X lines\" (on to begin with); under it a grey note says \"AMS Hand Over Mac has its own capture lines (type capture).\"",
            ]),
            ("Changed", [
                "Timer words. Before: timer needed its word in front. Now: 10m, 30s, 2h, 1.5h, 90 sec and 10 min alone start a timer; a bare number does nothing, and 5 m in ft or 10 min in s stay conversions.",
                "AMS Hand Over Mac missing or old. Before: its lines always looked the same. Now: with Hand Over missing, all six lines say in amber \"AMS Hand Over Mac is not on this Mac\" and Return beeps; with a Hand Over older than 0.20, the five capture lines say in amber \"Needs AMS Hand Over Mac 0.20 or newer — opens the app instead\".",
                "The bar's note can now be grey (busy) or amber (did not work, 2 seconds) as well as green.",
                "Signs in this app has nine new signs, and How it works has five new parts (Weeks and dates, Translate, Hand Over and the iPhone, Quit, restart, eject, mute, Bluetooth, Add to PARAGON) and new lines in five older parts.",
                "121 rule tests (before 114): new ones for the Hand Over versions, the received files, the week and date answers, hiding, the snippet undo and the new commands.",
            ]),
            ("Fixed", [
                "Timer words. Before: timer 2 hours, timer 2 mins and timer 3 minutes never worked; the bar showed no timer. Now: all of them start one.",
                "Sums with a slash: 10/05 stays the sum 10 \u{00F7} 5 = 2 and 12/10 gives 1.2; only a day above 12 (25/12) or a date with a year (10/05/2027) is read as a date.",
                "Send all keeps your collection when sending fails; it is emptied only after everything went.",
                "Eject leaves network shares alone; only discs and drives plugged into this Mac go.",
                "Lines you typed yourself (a sum, a timer, a translation) cannot be hidden, only app and Mac lines can.",
                "Backspace undoes a snippet only right after it was typed, in the same app, and never when the key was held down.",
                "A translation always belongs to what you typed last, and it comes after the best lines so they do not jump down.",
            ]),
            ("Good to know", [
                "Not tried by hand yet: sending to the iPhone, the received list, translating, Bluetooth, eject, force quit, hiding, the last text and the snippet undo were built and tested by rule tests only. The amber words do not show in the preview pane.",
            ]),
        ]),
        Release(version: "0.18.1", date: "2026-12-08", sections: [
            ("New", [
                "⌘, opens Settings from the bar. Before: with the bar open, ⌘, did nothing; Settings could only be reached from the rocket in the menu bar (\"Settings…\") or by typing \"settings\" in the bar and pressing Return. Now: press ⌘, with the bar open and the bar closes and the Settings window opens, on the page it showed last. It works whatever is typed and whichever line is chosen.",
                "A small gear with the words \"⌘, Settings\" now stands at the right end of the key strip under the list (the grey line \"↩ Open · ⌘↩ Show in Finder · …\"). Before: the strip had no Settings entry. Now: a click on the gear does the same as the key. The strip shows only while the list has lines, as before.",
            ]),
        ]),
        Release(version: "0.18", date: "2026-12-08", sections: [
            ("New", [
                "Six new lines for AMS Hand Over Mac. Type capture, screenshot, quick mark or hand over: \"Capture area\", \"Open AMS Hand Over Mac\", \"Capture window\", \"Capture full screen\", \"Text capture\" and \"Repeat last area\", in that order. Before: a capture could only be started with ⌃ ⌥ Q or from Hand Over's menu bar sign. Now: Return on a capture line starts it from the bar (drag over the screen, click a window, take the whole screen, read text, or repeat the last area). \"Open AMS Hand Over Mac\" opens the app and shows its window with Settings and How it works.",
                "The capture lines need AMS Hand Over Mac 0.20 or newer. With an older one, each of them just opens the app instead, and nothing else happens. If Hand Over is not on the Mac, none of the lines does anything. If CleanShot X is on the Mac too, its own lines (\"CleanShot: Capture area\" …) come after these six.",
            ]),
        ]),
        Release(version: "0.17.3", date: "2026-12-07", sections: [
            ("Fixed", [
                "Emoji with two colons. Before: typing ::thumb in the bar showed nothing, because the emoji names start with one colon (:thumbs up:) and the second colon made the name fit nowhere. Now: two or more colons at the start count as one, so ::thumb, :thumb and thumb all find 👍 and 👎. Snippets whose keyword really starts with two colons (the Dynamic Content group) are found as before.",
            ]),
        ]),
        Release(version: "0.17.2", date: "2026-12-06", sections: [
            ("Fixed", [
                "The Settings window stuck out past the right edge of the screen (on the MacBook it ended 163 points outside, cutting off \"Edit group\" and \"Off in apps…\"). Before: the window was only moved inside the screen at the moment it opened, so when a page made it wider afterwards it stayed outside. Now: it is checked again right after opening and at every size change, and always pulled back inside the visible screen.",
            ]),
        ]),
        Release(version: "0.17.1", date: "2026-12-05", sections: [
            ("New", [
                "A Place for every test. Before: the file could not tell two Wi-Fi networks apart except by their addresses, because macOS hides the network's name. Now: click a test, type a Place (Hotel, Balcony, Office) or pick one you used before, and Save. The place is remembered for that router address: earlier tests on the same router without a place get it too, and every new test on it gets it by itself. It shows first in the test's line and in a new Place column of the iCloud file (the next export has it).",
            ]),
        ]),
        Release(version: "0.17", date: "2026-12-05", sections: [
            ("New", [
                "Every speed test is kept. Before: only the last 10 tests, with just download and upload, and they were lost with \"Remove history\". Now: all tests stay on this Mac, each with the connection it used: ping, web address lookup, Wi-Fi signal and details, router, DNS server, this Mac's address, the public address, and whether it was the SIM modem or another network. For the SIM modem it also writes the SIM card's plan, the day the card started, and the modem's signal bars (read from AMS SimCard Menu, which is never changed). The 10 old tests are brought over.",
                "Export all to iCloud. A new button in the Speed window's history box writes one file with every test: Documents/03 Home/02 IT/01 SW/AMS Launch Mate/speed-history.csv. It opens in Numbers and Excel, oldest test first. Press it again any time; the file is made fresh from everything, with your latest comments. \"Show in Finder\" appears after an export.",
                "Comments. Click a test in the history to write a comment (Cancel, or Save with ⌘↩; Return starts a new line). A small speech bubble marks tests that have one, and the comment is in the export.",
                "\"Remove history\" now asks first, and says the exported file stays.",
            ]),
            ("Fixed", [
                "The app closed by itself when the mouse pointer was over a graph in the Speed window before the graph had its first value (0.16.2 and 0.16.3). Now nothing happens until there is a value.",
            ]),
            ("Good to know", [
                "The Wi-Fi network's name is not in the file: macOS hides it from apps. The router address, public address, channel and the SIM card line tell the networks apart. Comments are the place for \"hotel\", \"balcony\" and so on.",
                "The connection is read about 10 seconds after a test ends, so the line first appears with only the speeds. Tests from before 0.17 have only download and upload.",
            ]),
        ]),
        Release(version: "0.16.3", date: "2026-12-05", sections: [
            ("New", [
                "A switch for the sound. Before: the Ping / Basso sound at the end of a speed test could not be turned off. Now: Settings › The bar has \"Sound when the speed test ends\" (on to begin with).",
                "A hint on the graphs. The first time you click a graph, a small line under it says \"Stays 4 seconds, then the newest value comes back.\" It shows once, then never again (pointing with the mouse without clicking shows no hint).",
            ]),
        ]),
        Release(version: "0.16.2", date: "2026-12-04", sections: [
            ("New", [
                "Test marks on the graphs. Before: you could not see on a graph when the speed test ran. Now: a dotted line with the word \"start\" and another with \"end\" are drawn on all five graphs, so you see what the test did to ping, signal and lookup.",
                "Click a graph to see the value at that second. Before: only the newest value stood at the top right. Now: move the pointer over a graph, or click and drag, and a dot with a line shows that moment, and the top right reads for example \"12 s ago: 34.5 Mbit/s\". A click or drag stays 4 seconds, then the newest value comes back.",
                "A sound when the test is over. Before: silence. Now: a soft \"Ping\" when the numbers are ready, and a low \"Basso\" if the test did not work. It also sounds when the window is closed. There is no switch for it yet.",
            ]),
        ]),
        Release(version: "0.16.1", date: "2026-12-04", sections: [
            ("New", [
                "A timer in the Speed window. Before: while a test ran, the window said \"Testing… about 20 seconds\" and nothing moved. Now: it counts the seconds (\"Testing… 12 s of about 20 s\") with a progress bar. When the test is done, the line under the numbers counts up: \"Speed test at 21:04:12 · 35 s ago\" (then minutes, then hours). Before it showed only the clock time, without seconds.",
                "Time marks on all five graphs. Before: a graph was a bare line with no sense of time. Now: thin lines every 10 seconds (the one at 30 s is a little stronger) and under each graph \"60 s ago · 30 s ago · now\". The footnote says newest is on the right.",
            ]),
        ]),
        Release(version: "0.16", date: "2026-12-04", sections: [
            ("New", [
                "\"What it means\": a box in the Speed window that tells you in plain words if your internet is good. Before (0.15): only numbers (ping 400 ms, upload 3 Mbit/s, signal -72 dBm) and you had to know what they mean. Now: Ping, Download, Upload, Wi-Fi signal and Web address lookup (DNS) each get a mark and a word, plus one sentence, and a last sentence \"In short: …\".",
                "The words: Very good and Good (green tick), So-so (amber triangle), Bad (red cross in an octagon). Ping: under 30 ms very good, under 60 good, under 120 so-so, 120 or more bad (400 ms is bad: video calls stutter). Download: 100 Mbit/s or more very good, 25 good, 8 so-so, less bad. Upload: 20 very good, 5 good, 2 so-so, less bad. Wi-Fi signal: -55 dBm or stronger very good, -67 good, -75 so-so, weaker bad. Web address lookup: under 30 ms very good, under 80 good, under 200 so-so, else bad. A rough-guide line under the box says these limits.",
                "Ping is judged by the middle of the last 8 pings; while a test runs it says to wait, because a busy line always answers slower. Download and Upload come from the last speed test.",
                "A fifth live graph, \"Web address lookup\" (olive): how long the Mac needs to turn a web name into an address, one sample a second, in ms. Before: four graphs. Now: five.",
                "Button \"Trace the way\": shows the route to the internet, hop by hop (about 10 seconds, up to 12 hops, towards 1.1.1.1). Each line is an address and the time in ms, or \"no answer\". A note says one \"no answer\" is often normal; a long run of them means a break.",
                "\"Earlier speed tests\": the last 10 tests with date, download and upload in Mbit/s and a verdict mark (the weaker of download and upload). Kept on this Mac only. Button \"Remove history\" clears it.",
                "The network box (in the window and in the bar when you type ip, wifi or ping) now also shows Router (the box your Mac connects to), DNS (the server that looks up web addresses) and \"DNS answer: N ms\".",
                "In the bar: the Ping line starts with the verdict word, and the Download and Upload lines say the verdict word before \"Speed test at …\".",
            ]),
            ("Changed", [
                "Graph colours, so that green, amber and red mean only a verdict. Before: Ping green, Upload orange. Now: Ping magenta, Wi-Fi violet, Download blue, Upload brown, Web address lookup olive.",
                "The Speed window is 500 wide and 720 tall (before 480 wide) and scrolls.",
                "Signs in this app: the green tick, the amber triangle and the new red cross in an octagon are explained for the Speed window.",
                "111 rule tests (before 110; 1 new for the verdicts).",
            ]),
        ]),
        Release(version: "0.15", date: "2026-12-04", sections: [
            ("New", [
                "The Speed window. Before (0.14 and older): Return on \"Internet speed test\" ran the test inside the bar (Testing…, then Download, Upload, Responsiveness lines); closed the bar meanwhile, an alert showed the result. Now: Return on \"Internet speed test\", or on any speed result line, closes the bar and opens a window \"Internet speed\" (480 wide, a Close button, Esc closes it).",
                "The window shows the last test (Download, Upload, Responsiveness and the time of the test) with a full-colour blue button \"Run speed test\" (about 20 seconds). The first time the window opens, it starts a test by itself.",
                "Under it, the network box from 0.14: Wi-Fi signal, Wi-Fi details, This Mac, Public and Ping.",
                "Four live line graphs of the last 60 seconds, one sample per second: Ping to 1.1.1.1 (green, ms, a gap when nothing answers), Wi-Fi signal (violet, dBm, scale -95 to -30), Download now (blue, Mbit/s) and Upload now (orange, Mbit/s).",
            ]),
            ("Good to know", [
                "Download now and Upload now count all traffic on the Mac's network ports (en0, en1), not only Launch Mate's, so a running speed test shows as a big hill. The graph colours only appear inside the Speed window.",
                "The window reads only while it is open; closed, nothing is measured. Typing speed in the bar still shows the last result as blue lines, and the network lines (ip, wifi, ping) are unchanged.",
            ]),
        ]),
        Release(version: "0.14", date: "2026-12-04", sections: [
            ("New", [
                "Network lines in the bar. Before: the network had only the speed test (type speed: Download, Upload, Responsiveness, about 20 seconds). Now: type ip, wifi, net, network, ping or address and up to 5 blue lines appear: the Wi-Fi signal as a word and in dBm (Excellent, Good, Fair or Weak), the Wi-Fi line (standard, channel, speed in Mbit/s), This Mac (the address inside your home or office network), Public (the address the internet sees) and Ping (3 pings to 1.1.1.1, shown as for example 12 ms, 3 of 3 answered).",
                "Return on a line copies it. The lines are read in the background (about 10 seconds) and kept for 30 seconds, so typing again right away is instant.",
            ]),
            ("Good to know", [
                "Only the Public address asks the internet: one question to api.ipify.org, nothing else is sent. The Wi-Fi network name is not shown, because macOS hides it from apps. The speed test is unchanged.",
            ]),
        ]),
        Release(version: "0.13", date: "2026-12-04", sections: [
            ("New", [
                "The bar remembers what you pick after each typed word. Before: one habit list for everything. Now: if you type m and always pick AMS Mail Companion, that line stands first for m; for s it may be Safari. A word you never typed before uses what you picked after its first letters (ma uses m).",
                "Newer picks count more than old ones (this week gets a bonus), so the list follows what you do now. ⌘1 is your usual choice for that word.",
            ]),
        ]),
        Release(version: "0.12.1", date: "2026-12-04", sections: [
            ("Changed", [
                "The bar now follows your habits more strongly. Before: picking a line often added up to 20 points to its place (about 4 per doubling) and 5 for this week. Now: up to 40 points (7 per doubling; picked 12 times is worth about 26) and 10 for this week. What you pick most stands higher, even when another line matches the typed letters a little better. An exact short name still comes first.",
            ]),
            ("New", [
                "⌘1 to ⌘9 are back. Before (since 0.8.1): no number keys; you picked with ↑ ↓ and ↩. Now: hold ⌘ and press 1 to 9 to take the first nine lines of the list at once, as ↩ does. Each of those lines shows its ⌘ number at the right (the chosen line shows what ↩ does instead).",
                "The numbers follow what you see, top to bottom, also in Coloured groups. The bar still learns what you pick most, so your usual choice stands near the top. Lines from the 10th on have no number.",
            ]),
        ]),
        Release(version: "0.11.1", date: "2026-12-04", sections: [
            ("New", [
                "A second Mac command: \"Fans full speed for 10 minutes\". Type fan and it sits under the 1-minute line; Return runs both fans at full for 10 minutes, then the Mac decides again.",
            ]),
        ]),
        Release(version: "0.11", date: "2026-12-04", sections: [
            ("New", [
                "A new Mac command: \"Fans full speed for 1 minute\". Type fan (or cool, or hot) and press Return: AMS Fan Menu runs both fans at full speed for 1 minute, then the Mac decides again. If AMS Fan Menu is not open, it is opened first. Before: only AMS Fan Menu's own panel could do this. Now: one line in the bar.",
            ]),
        ]),
        Release(version: "0.10", date: "2026-12-03", sections: [
            ("New", [
                "Settings › Self-check (new page, graphite colour): one row each for permissions, the two ⌘ tap and snippet listener, the Hyper watcher, the keeper, your file, the iCloud file, the last run, and listener restarts in the last 24 hours — each marked Fine, Look at this or Off. A Check now button wakes a switched-off listener at once.",
                "A log file (health.log, next to your file): every start, every normal quit, every listener the Mac switched off, every tool that hung and was stopped, and crashes. The last 12 lines show on the Self-check page; Show the log in Finder and Copy the log are buttons there. It keeps the last 400 lines.",
                "The app now notices when its last run ended unexpectedly (crash, kill, power loss) and says so on the Self-check page and in the log.",
                "A red warning in the bar and in the menu when a key listener had to be restarted more than 3 times within a day. I looked clears it.",
            ]),
        ]),
        Release(version: "0.9", date: "2026-12-03", sections: [
            ("New", [
                "Typing bat, batt, bluetooth or devices now lists every connected device, with its kind: \"AirPods Pro (Headphones) — Case 70 % · L 95 % · R 92 %\", \"Magic Mouse — 45 %\". Before: only devices that told their level were shown, and only 6 lines. Now: a connected device that does not tell its level (many speakers and headsets) is still listed, last, as \"connected, no level reported\"; up to 14 lines; the same device is never shown twice.",
                "The last reading stays on screen while a fresh one is being read, and two readings never run at the same time.",
            ]),
            ("Safer", [
                "Every Mac tool the app calls (battery, Bluetooth, speed test, Shortcuts list, Caps Lock change, launch agent) now has a time limit and is stopped when it hangs. Before: a stuck tool could freeze the part of the app waiting for it, for good. Now: the longest wait is 5–60 seconds, then the app goes on.",
                "A watchdog looks at the key listeners every 5 seconds and right after the Mac wakes. Before: if the Mac switched a listener off without saying so, two ⌘ taps, snippets or the Hyper key stayed dead until a restart. Now: a switched-off listener is switched on again, a dead one is made anew, within 5 seconds. The Hyper watcher also drops any half-held key when this happens, so no key can stay stuck.",
            ]),
        ]),
        Release(version: "0.8.3", date: "2026-12-03", sections: [
            ("Fixed", [
                "The Settings window now always opens fully on your screen. Before: it could open partly off the right edge (the Keys page lost its right side, \"Show the card\" was cut off). Now: each time it opens it is moved inside the screen you are working on, and made smaller if the screen is smaller than the window.",
            ]),
        ]),
        Release(version: "0.8.2", date: "2026-12-03", sections: [
            ("New", [
                "Settings › Keys has a new button, Fix stuck capitals. One click and everything you type is in small letters again. Before: when the letters got stuck in capitals there was no way to fix it from the app.",
            ]),
        ]),
        Release(version: "0.8.1", date: "2026-12-03", sections: [
            ("Fixed", [
                "Capital letters no longer get stuck. Before: switching on \"Caps Lock is the Hyper key\" could leave all letters in capitals, and the Caps Lock key could not switch them off. Now: whenever Caps Lock changes its job (switch on, switch off, quitting the app) the capitals are switched off by themselves.",
            ]),
        ]),
        Release(version: "0.8.1", date: "2026-12-03", sections: [
            ("Changed", [
                "The ⌘1 to ⌘9 keys and the small ⌘ numbers beside the lines are gone. Before: the first nine lines each had a ⌘ number. Now: the bar learns instead — what you pick most often, and most lately, stands at the top, so ↩ takes it at once.",
                "In the Slim list each line still names its kind (App, Link …).",
            ]),
        ]),
        Release(version: "0.8", date: "2026-12-03", sections: [
            ("New", [
                "The list in the bar scrolls: scroll with the mouse or the trackpad, or keep pressing ↓. Before: only the first 9 lines showed and the rest could not be reached. Now: up to 40 lines (typing ams shows all your AMS apps).",
                "↑ ↓ keep the chosen line in sight; the bar stays the same height (about nine lines) and the list moves inside it.",
            ]),
            ("Changed", [
                "",
            ]),
        ]),
        Release(version: "0.7.1", date: "2026-12-03", sections: [
            ("New", [
                "Type sett (or settings) in the bar: the first line is now \"Settings — AMS Launch Mate\"; ↩ opens this app's Settings. Before: the bar only offered the Mac's System Settings pages.",
            ]),
        ]),
        Release(version: "0.7", date: "2026-12-03", sections: [
            ("New", [
                "Group \"AMS apps\": one snippet for each of your 46 AMS apps. Type AMS in the bar and they all show; ↩ types the name. Before: no snippets for your apps.",
                "Short words: type ams and two letters, for example amsdm becomes AMS Deck Mate, amsdc becomes AMS Dictation Companion, amswo becomes AMS Workouts. Always two letters, and no two apps share them.",
                "A new AMS app installed on this Mac gets its line and short word by itself, within a minute of the next time the bar looks for apps. A line you remove stays removed; a line you change is left alone.",
                "Apps that live only on the iPhone are not seen on the Mac: add those by hand in Snippets.",
            ]),
        ]),
        Release(version: "0.6", date: "2026-12-03", sections: [
            ("New", [
                "Launcher key: Settings › The bar has a new row \"Launcher key\". Press Change…, then the keys you want (for example ⌘ Space) and the bar opens with them. Before: only two taps on ⌘ opened the bar.",
                "The two taps on ⌘ keep working beside it. Off removes the new key again.",
                "Space can now be part of a key (it shows as ⌘Space).",
                "⌘ Space belongs to Spotlight: switch Spotlight's key off first (System Settings › Keyboard › Keyboard Shortcuts › Spotlight), else the row says another app uses it.",
            ]),
        ]),
        Release(version: "0.5", date: "2026-12-02", sections: [
            ("New", [
                "Timer: type timer 3 in the bar and press Return — a 3 minute timer starts. Before: no timer in the bar.",
                "A number alone means minutes (timer 1.5 = 90 seconds); add s, min or h for seconds, minutes or hours (timer 45s, timer 2h).",
                "While a timer runs, the flame of the rocket in the menu bar slowly stretches and shrinks, and the time left shows beside it in small digits of equal width (the menu bar does not shift), and at the top of the bar when you open it empty.",
                "When the time is up, a large, rounded, bright green window blinks in the middle of the screen with bells, a timer symbol, \"Timer finished\" and an OK button and the Mac plays a sound; click or press any key to close it. Before: a small grey message window.",
                "Type timer alone to see the running timers; Return on one stops it.",
                "Timers count by the clock, so one still ends on time after the Mac slept.",
                "A timer lives while the app runs; quit the app and the timer is gone.",
            ]),
        ]),
        Release(version: "0.4.3", date: "2026-12-02", sections: [
            ("Changed", [
                "The menu bar rocket has colour now: the two stars are yellow, its round window is blue and the flame is orange. Before: all in one colour.",
                "The rocket's body stays dark by day and light by night, like the other icons in the menu bar.",
                "The round window is a little bigger, so its blue shows at menu bar size.",
            ]),
        ]),
        Release(version: "0.4.2", date: "2026-12-02", sections: [
            ("Changed", [
                "The rocket in the menu bar has two small stars beside it: a bigger one at the upper left, a smaller one at the lower right.",
            ]),
        ]),
        Release(version: "0.4.1", date: "2026-12-02", sections: [
            ("Changed", [
                "The menu bar icon is now a small rocket taking off. Before it was a magnifier with a sparkle.",
                "The rocket follows the Mac's day and night look, like the other icons in the menu bar.",
                "How it works › Signs in this app shows the rocket.",
            ]),
        ]),
        Release(version: "0.4", date: "2026-12-02", sections: [
            ("A key of its own", [
                "New Settings page Keys, between Short names and The bar. Its second block, Your keys, is a list: each row has the key cap (Hyper C, ⌃⌥K, ⌥⌘F5), the name of the thing, and in grey what it is: App, Link, Folder or file, Web address or Apple Shortcut.",
                "New key opens a window with Cancel and Save (Esc is Cancel). First choose what it opens: an App from the list of apps, one of your Links, a Folder or file (Choose… opens the Mac's file window), a Web address (typed; pages inside apps such as amspara://capture work too) or an Apple Shortcut from the Mac's own list.",
                "Then Record key…: hold ⌘, ⌃ or ⌥ (or Caps Lock, when Hyper is on) and press a key. A key needs ⌘, ⌃ or ⌥, so ordinary typing is never caught.",
                "A key already used inside Launch Mate is refused with a red line, for example Safari has this key already.",
                "An amber triangle on a row says Another app uses this key already, or Its link was removed.",
                "Pressing the key from anywhere on the Mac: an app opens or comes to the front, a link or web address opens, a folder opens in Finder, a Shortcut runs.",
                "Remove puts a key on the Removed page, where Bring back returns it. Nothing is deleted.",
                "Your keys are in the shared iCloud file too, so both Macs have them (file format 3). A Mac still on 0.3 leaves such a file alone, as before.",
            ]),
            ("The Hyper key on Caps Lock", [
                "The Keys page has a switch, Caps Lock is the Hyper key. It starts off; you switch it on yourself.",
                "On: hold Caps Lock and press another key, and the Mac counts ⌃⌥⇧⌘ held together, called Hyper. That gives you a whole set of keys no other app uses.",
                "A short tap on Caps Lock alone (up to 0.3 seconds) is Escape. This has its own switch, A short tap is Escape, which is on.",
                "Holding Caps Lock alone for 1 second shows the card of your keys. Its own switch, Holding it for a second shows the card of your keys, is on.",
                "While this is on, Caps Lock no longer writes capital letters. Switching it off, or quitting the app, gives Caps Lock back.",
                "It uses the Mac's own key swap and a key watcher that needs the permission Type for you (Accessibility), which you gave already. The swap is made again at every start of the app, because a restart of the Mac forgets it.",
                "If another tool has changed Caps Lock already, Launch Mate leaves it alone and says so in amber: Another tool has changed Caps Lock already. Launch Mate leaves it alone.",
                "It works on the built-in keyboard and on any plugged-in keyboard.",
            ]),
            ("The card of your keys", [
                "A small floating window lists every key and what it opens, Hyper keys first.",
                "It shows while Caps Lock is held alone for 1 second, and goes when you let go or press a key.",
                "Also from the bar: the line Card of your keys. And on the Keys page: the button Show the card. Opened that way, Esc or a click closes it.",
            ]),
            ("Apple Shortcuts in the bar", [
                "Every Shortcut of the Mac is a line in the bar, under Commands in indigo, with the grey words Apple Shortcut.",
                "Found by its name or by the word shortcut.",
                "↩ runs it, and the bar says Running…  ⌘↩ opens it in the Shortcuts app, to change it.",
                "The list is read from the Mac each time the bar opens, but at most once a minute.",
                "A Shortcut can get a key of its own on the Keys page.",
            ]),
            ("Changed", [
                "The snippet picker's key now reads Hyper P when it uses all four modifier keys.",
                "How it works: three new parts, A key of its own, The Hyper key and Apple Shortcuts, each with a picture by day and night.",
                "Signs in this app: the sky colour of the Keys page, the grey key cap, the word Hyper on a cap, and the amber triangle and red words now also cover keys.",
                "Nothing of 0.3 was removed.",
            ]),
        ], closing: "Coming next: the Mac mini gets the app, and ⌥ Space moves over from Alfred."),
        Release(version: "0.3", date: "2026-12-02", sections: [
            ("Your things in iCloud", [
                "New Settings page iCloud. Your snippets, groups, links, short names, web searches and the list of apps where snippets stay off now also live in one file in your Documents folder, which iCloud carries to your other Mac: Documents/03 Home/02 IT/01 SW/AMS Launch Mate/launch-mate.json.",
                "A second Mac with Launch Mate gets the same things by itself. A change on one Mac shows on the other within moments of iCloud bringing the file. There is no button to press.",
                "Changes are joined thing by thing: the newer change of one snippet wins, and a change made on the other Mac to a different snippet is kept. Nothing is deleted. Remove on one Mac removes on the other too, and the thing waits on the Removed page.",
                "Each Mac keeps its own copy as before, and its own dated safety copies for 30 days; the safety copies stay on each Mac, in Application Support, and are not moved to iCloud. The app works without iCloud; the changes travel when iCloud is back.",
                "Stays on each Mac: what you pick often, the look of the bar, the picker key, the permissions and the safety copies.",
                "The app never writes over a shared file it cannot read. If iCloud has not brought the file yet, it waits. A Mac with nothing of its own never writes an empty file.",
                "If two Macs write in the same moment, iCloud sets one copy aside, and that copy is joined in too.",
                "The page shows a status line, the folder with a Show in Finder button, a Sync now button, and two short lists: Shared between your Macs and Stays on this Mac.",
                "Status lines: green tick In step with iCloud (with the time it was last written); amber clock Waiting for iCloud to bring the file to this Mac; amber clock Looking for your things in iCloud — this Mac has none of its own yet; amber triangle The folder cannot be reached — allow Documents for AMS Launch Mate in System Settings › Privacy & Security › Files and Folders (looked at again every 30 seconds); amber triangle A newer AMS Launch Mate wrote the shared file, install it on this Mac too; amber triangle Documents is not in iCloud on this Mac — the file is kept here but does not travel; red triangle The shared file cannot be read, with a button Use this Mac's copy.",
                "Use this Mac's copy asks first. The unreadable file is kept under Safety copies.",
                "The first time, the Mac asks once whether AMS Launch Mate may use the Documents folder. Say yes. If you say no, an amber triangle tells you where to allow it in System Settings, and the app looks again every 30 seconds.",
                "Every thing now carries the time of its last change (file format 2). A file written by a newer version is never written over by an older one.",
            ]),
            ("File search", [
                "Type a space first, then part of a name: files and folders from the whole Mac appear (the list Spotlight keeps), up to 9. The best fit of the name comes first, then the one opened last.",
                "Type in and some words (in invoice 2026): files that have those words inside.",
                "Type ~ or / first to walk through folders. ~/Doc lists what in your home folder starts with Doc. After a / the content of that folder is listed, and typing narrows it.",
                "On a file line: ↩ opens it, ⌘↩ shows it in Finder, ⌥↩ copies its path, ⌘Y looks at it without opening it (Quick Look; Esc or its close button closes it and the bar has the keyboard again), ⇥ goes inside a folder, ⌥↑ collects it, and ⌥↑ again takes it out.",
                "A strip of keys under the lines shows the keys of the chosen line, in all three looks, for every kind of line.",
                "On an app line, ⇥ shows that app's last files, from the Mac's own list of recent files. The app's name stands in a capsule left of the field; typing narrows the list, and Backspace in the empty field goes back.",
                "File lines have their own colour (olive) and heading, Files.",
                "The whole Mac is searched through Spotlight's list: at most the first 1,500 finds are looked at, a search is cut after 3 seconds, and hidden things, the inside of apps and build folders are left out. Nothing is sent anywhere. For Desktop, Documents and Downloads the Mac may ask once.",
            ]),
            ("Collecting files", [
                "⌥↑ puts the chosen file in your collection; ⌥↑ on a collected file takes it out again (the bar says Taken out). A line under the field says, for example, 2 collected: a.pdf, b.pdf, and each collected file carries a small tray mark in the olive colour.",
                "With the field empty, the bar then offers: Open all 2, Show all 2 in Finder, Copy the 2 files (paste them into Finder or a mail), Copy the 2 paths and Empty the collection.",
                "The collection stays until you use one of these lines or quit the app.",
            ]),
            ("How it works and signs", [
                "How it works: three new parts, Files, Collecting files and iCloud, each with a picture by day and night. The part The bar mentions files.",
                "Signs in this app: the olive colour for a file or folder, the small tray mark for a file in the collection, the cloud colour for the iCloud page, the green tick also means in step with iCloud, a new amber clock for waiting for iCloud, and the red triangle for a shared file that cannot be read.",
            ]),
            ("Changed", [
                "The grey words in the field now read: Type a name, a sum or a web address — a space first finds files.",
                "Nothing of 0.2 was removed.",
            ]),
        ], closing: "Coming next: the Hyper key and Apple Shortcuts."),
        Release(version: "0.2", date: "2026-12-02", sections: [
            ("New in the bar", [
                "Web addresses: type example.com (or any address) and ↩ opens it in your browser; ⌘↩ copies it.",
                "Web searches: a short word, a space, then words — g red cats searches Google. Ready-made: g Google, yt YouTube, w Wikipedia, m Apple Maps, d DuckDuckGo. Typing only the short word shows a hint line; ↩ on it adds the space for you.",
                "System Settings pages by name: 39 pages, such as Bluetooth, Displays, Sound, Battery, Keyboard, Wi‑Fi or Privacy & Security. Typing settings lists them.",
                "CleanShot X: capture area, window or full screen, previous area, scrolling capture, record screen, read text from the screen, history, hide or show desktop icons. Found by clean, screenshot, record or ocr. Only shown when CleanShot X is on the Mac.",
                "Switch day and night look: turns the whole Mac light or dark (also found by dark mode). The Mac asks once whether Launch Mate may control System Events.",
                "Battery (0.9): type bat, batt, bluetooth or devices to see everything connected: the Mac, keyboards, mice, trackpads, headphones (AirPods left, right, case), speakers. A device that does not tell its level is still listed, as \"connected, no level reported\", at the end. Read fresh each time the bar opens. ↩ copies a line.",
                "Internet speed test: about 20 seconds with the Mac's own test; the bar shows Testing… then download, upload and responsiveness. Closed the bar meanwhile? A small window shows the answer. Typing speed later shows the last result and its time.",
            ]),
            ("Snippets", [
                "Snippet picker: its own key, ⌥⌘P, opens the bar with snippets only (most picked first); ↩ types the one you pick. Also in the menu bar menu as Pick a snippet.",
                "The picker's key can be changed (Change…, then press the new key) or switched off on Settings › The bar. If another app already uses the key, for example Alfred, the page says so in amber.",
                "New snippet from marked text: mark text in any app, then choose it in the menu bar menu or the bar. The snippet window opens with the text filled in; give it a keyword and Save.",
                "Other apps can hand text over too: amslaunch://new-snippet?text=… (for PopClip or AMS Text Mate).",
                "Alfred warning: if Alfred expands the same keywords again (words vanish), a red line says so in the bar, the menu and on the Snippets page, with how to fix it and an I fixed it button. While Alfred runs, the Snippets page shows a small reminder.",
            ]),
            ("Settings", [
                "New page Web searches: add, change and Remove searches; removed ones wait on the Removed page.",
                "The bar page has a new Snippet picker row.",
                "How it works: three new parts — Web addresses and searches, Mac actions, Snippet picker and new snippets — each with a picture by day and night. Signs in this app: web search, Snippets only, and wider meanings for blue and red.",
            ]),
        ]),
        Release(version: "0.1.1", date: "2026-12-02", sections: [
            ("Opening the app", [
                "New: opening AMS Launch Mate by its name (in Alfred, Spotlight or Finder) while it is running now shows its settings window. Before, nothing happened, because the app lives in the menu bar and has no window of its own.",
                "While the Mac has not allowed keys and typing yet, that window opens on the Permissions page.",
            ]),
        ]),
        Release(version: "0.1", date: "2026-12-02", sections: [
            ("The bar", [
                "Tap ⌘ twice, quickly and with no other key in between, to open the bar in any app. The same two taps close it again, and so does Esc. Settings › The bar also has a Launcher key (for example ⌘ Space) that does the same.",
                "The bar floats over the app you were in, so that app stays in front and gets the text afterwards.",
                "Type to find apps, links, snippets and Mac commands. Capital letters, accents and spaces at the ends do not matter.",
                "A name is found from its start, from the start of any word, from the first letters of its words (fs finds Financial Steward) or from letters in order.",
                "Your own apps, the ones called AMS …, come first. What you pick often, and what you picked this week, rises.",
                "Nine lines show, up to 40 are found: scroll, or ↑ ↓ and Tab move, ↩ does what the chosen line says, and a click does the same.",
                "The chosen line says what Return does: Open, Type it, Run or Copy. What you pick most often rises to the top by itself.",
                "⌘↩ does the other thing: an app is shown in Finder, a link's address is copied, a snippet's text is copied.",
                "With nothing typed, the bar shows what you picked most.",
                "Four Mac commands: Sleep, Lock the Mac, Empty the Bin and Quit all apps. The last two ask first. A fifth line opens Launch Mate's settings. \"Fans full speed for 1 minute\" asks AMS Fan Menu (type fan). Type capture or hand over for six AMS Hand Over Mac lines: capture an area, a window, the full screen or text, repeat the last area, or open the app.",
                "ipadext makes the iPad near the Mac an extended screen; ipadoff gives it back.",
                "A sum, a unit, a currency or a time zone gets its answer as you type, in a blue line on top. ↩ copies it.",
                "Sums: + − × ÷ ^, brackets, and percent (15% of 240, or 240 + 15%). Decimal comma or point, and spaces between thousands, both work.",
                "Units: length, weight, volume, speed, area, time and temperature (5 km in mi, 70 kg in lb, 20 c in f).",
                "Money: the European Central Bank's daily rates, fetched when the app starts and kept on this Mac (100 usd in sek, $50 in eur).",
                "Time zones: 3pm in Tokyo, 15:30 London in New York, time in Sydney. A weekday in brackets shows when the day differs from yours.",
            ]),
            ("Snippets", [
                "Type a keyword in any app and it is replaced by your text. The text is typed for you, so the clipboard is never touched.",
                "A keyword that starts with a letter only counts at the start of a word, so addr does not fire inside roadaddr. Keywords that start with a sign, such as ;reg, fire anywhere.",
                "Groups have a name, a colour, an optional sign typed before every keyword (;) and one typed after, and an on/off switch.",
                "Snippets can also be only for the bar: no keyword, or \"Expands while typing\" switched off.",
                "Placeholders: {date}, {time} and {datetime}, with a shift ({date +1d}, {date -2w}, {time +30m}) and a form ({date:long}, {date:yyyy-MM-dd}); {clipboard}; {cursor}.",
                "Fill-in snippets: {ask:Name} opens a small window that asks for each word, then types the text with your answers. Cancel or Esc types nothing.",
                "Five buttons in the editor put a placeholder in for you: Date, Time, Clipboard, Cursor here and Ask for.",
                "Snippets stay off in the apps you choose (Snippets › Off in apps), while the bar is open and in Launch Mate's own windows. They rest in password fields, where the Mac lets no app read keys.",
                "A keyword already used by another snippet is refused, with the name of that snippet, and up to three free keywords to click instead.",
                "A keyword that starts with another snippet's keyword, or is the start of one, is refused too: the shorter one always fires first, so the longer one could never fire.",
                "Search all snippets by name, keyword or text. Remove hides a snippet or a group; Removed brings it back.",
            ]),
            ("Links and short names", [
                "A link opens a web page, a page inside an app (such as amspara://capture) or a folder or file on the Mac.",
                "Choose a folder or file with a button, or try a link before you save it.",
                "A short name finds a link or an app at once: type it and that line comes first.",
                "Short names for apps are made on their own page: choose an app, type a few letters.",
            ]),
            ("Looks", [
                "Slim list: one plain list, each line says in grey what it is.",
                "Coloured groups: lines gathered under a coloured heading for each kind (Apps, Links, Snippets, Commands, Answer). This is the look the bar starts with.",
                "List with a preview: a wider bar with a panel on the right that shows the line you are on, and a strip of keys under it.",
                "Switch in Settings › The bar. It changes at once, even while the bar is open.",
            ]),
            ("Bring over from Alfred", [
                "Copies your snippets, with their groups and signs in front, and simple open-a-page and open-a-folder workflows from Alfred.",
                "Nothing in Alfred is changed. A second run only adds what is new, and never brings back what you removed.",
                "The page says first what would be added. The emoji pack can be left out.",
                "A group whose keywords are plain letters, with no sign to type first, starts switched off: ordinary words can never set it off. Its snippets are still found in the bar. Give the group a sign to type first (Edit group) and switch it on to use it while typing.",
                "Before anything is added, your file is kept in Safety copies under a name that starts with before-bringing-over. If that copy cannot be written, nothing is changed.",
            ]),
            ("Safety", [
                "Nothing is ever deleted. Remove only hides; the Removed page brings it back.",
                "Your things live in one file on this Mac, in ~/Library/Application Support/AMS Launch Mate. Before each change a safety copy of the file is made, and one dated copy per day is kept for 30 days.",
                "If the file cannot be read, it is put aside, never overwritten, and the safety copy or the newest dated copy is used. An amber line says so.",
                "A file with no groups never replaces a good one. If a save fails, a red line says so and the next change tries again.",
                "What you picked in the bar is kept apart, so losing it never harms your things.",
            ]),
            ("On the Mac", [
                "Lives in the menu bar (a small rocket taking off, with yellow stars, a blue window and an orange flame). The menu opens the bar, a new snippet, How it works, Settings and Quit.",
                "Two permissions, asked once: Input Monitoring to notice keys, Accessibility to type. The Permissions page shows each, with a button to allow it and one to reopen the app.",
                "Without Accessibility nothing is erased or typed; a snippet chosen in the bar goes to the clipboard instead.",
                "Open at login is on from the first start. A keeper opens the app again if it stops unexpectedly, and Quit ends it for good.",
                "Only one copy runs at a time.",
                "Installed straight on this Mac, not through TestFlight.",
            ]),
        ], closing: "Coming next: file search, then the Hyper key and Apple Shortcuts."),
    ]
}

// MARK: - Pictures

private func guideImage(_ name: String, dark: Bool) -> NSImage? {
    guard let url = Bundle.main.url(forResource: "\(name)-\(dark ? "night" : "day")", withExtension: "png") else { return nil }
    return NSImage(contentsOf: url)
}

/// A picture of the real screen, rounded, with a hairline border and the numbered circles.
private struct GuidePicture: View {
    let part: GuidePart
    let image: NSImage
    var maxWidth: CGFloat = 560

    var body: some View {
        Image(nsImage: image)
            .resizable().interpolation(.high).scaledToFit()
            .frame(maxWidth: maxWidth)
            .overlay(GeometryReader { box in
                ForEach(part.marks, id: \.number) { mark in
                    Text("\(mark.number)")
                        .font(.caption.bold()).foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(part.colour))
                        .position(x: box.size.width * mark.x, y: box.size.height * mark.y)
                }
            })
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.secondary.opacity(0.35), lineWidth: 0.5))
    }
}

private struct BiggerPicture: View {
    let part: GuidePart
    let image: NSImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 10) {
            Label(part.title, systemImage: part.symbol).font(.headline).foregroundStyle(part.colour)
            GuidePicture(part: part, image: image, maxWidth: 820)
            Button { dismiss() } label: { Label("Done", systemImage: "checkmark").frame(minWidth: 84) }
                .buttonStyle(.borderedProminent).tint(part.colour)
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("guideDone")
        }
        .padding(14)
        .onExitCommand { dismiss() }
    }
}

// MARK: - How it works

struct GuideView: View {
    @Environment(\.colorScheme) private var scheme
    @State private var enlarged: GuidePart?

    private func image(for part: GuidePart) -> NSImage? {
        part.picture.flatMap { guideImage($0, dark: scheme == .dark) }
    }

    /// The first part whose picture is really there: it carries the "Click the picture" line.
    private var firstWithPicture: String? {
        GuideData.parts.first { image(for: $0) != nil }?.id
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label("How it works", systemImage: "questionmark.circle")
                    .font(.title3.bold()).foregroundStyle(Palette.guide)
                ForEach(GuideData.parts) { part in
                    partView(part)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(item: $enlarged) { part in
            if let picture = image(for: part) { BiggerPicture(part: part, image: picture) }
        }
    }

    @ViewBuilder private func partView(_ part: GuidePart) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(part.title, systemImage: part.symbol).font(.headline).foregroundStyle(part.colour)
            if let picture = image(for: part) {
                Button { enlarged = part } label: { GuidePicture(part: part, image: picture) }
                    .buttonStyle(.plain)
                    .help("Click to see it bigger")
                    .accessibilityIdentifier("guidePicture-\(part.picture ?? "")")
                if part.id == firstWithPicture {
                    Text("Click the picture to see it bigger.").font(.caption).foregroundStyle(.secondary)
                }
            }
            if part.picture == nil && part.lines.isEmpty {
                SignsGrid()
            } else {
                ForEach(part.lines) { line in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if let n = line.number {
                            Text("\(n)").font(.caption.bold()).foregroundStyle(.white)
                                .frame(width: 18, height: 18)
                                .background(Circle().fill(part.colour))
                        }
                        Text(line.text).font(.callout)
                    }
                }
            }
        }
    }
}

/// The signs, drawn for real, in two columns.
private struct SignsGrid: View {
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14, alignment: .topLeading),
                            GridItem(.flexible(), spacing: 14, alignment: .topLeading)],
                  alignment: .leading, spacing: 6) {
            ForEach(GuideData.signs) { sign in
                HStack(alignment: .center, spacing: 8) {
                    sample(sign.sample).frame(width: 64, alignment: .center)
                    Text(sign.meaning).font(.callout).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private func sample(_ sample: GuideSign.Sample) -> some View {
        switch sample {
        case .symbol(let name, let colour):
            Image(systemName: name).font(.title3).foregroundStyle(colour)
        case .words(let text, let colour):
            Text(text).font(.caption).foregroundStyle(colour).lineLimit(1)
        case .capsule(let text):
            Text(text).font(.caption.monospaced())
                .padding(.horizontal, 5).padding(.vertical, 1)
                .background(.quaternary, in: Capsule())
        case .dot(let colour):
            Circle().fill(colour).frame(width: 10, height: 10)
        case .rocket:
            Image(nsImage: RocketIcon.image())
        }
    }
}

// MARK: - What's new

struct NewsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label("What's new", systemImage: "sparkles")
                    .font(.title3.bold()).foregroundStyle(Palette.news)
                ForEach(GuideData.releases) { release in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(release.version) — \(release.date)").font(.headline)
                        ForEach(Array(release.sections.enumerated()), id: \.offset) { _, section in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(section.heading).font(.callout.bold()).foregroundStyle(Palette.news)
                                ForEach(Array(section.items.enumerated()), id: \.offset) { _, item in
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Text("•").foregroundStyle(.secondary)
                                        Text(item).font(.callout)
                                    }
                                }
                            }
                        }
                        if let closing = release.closing {
                            Text(closing).font(.callout).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
