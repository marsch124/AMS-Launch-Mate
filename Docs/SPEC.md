# AMS Launch Mate — specification

Version 0.37.1 (build 63), 17 December 2026 — see "Number keys on snippet results (0.37)", "Keyword that starts with another (0.36)", "Free keywords when one is taken (0.35)", "Colour in every edit window (0.34)" and "Snippet window colour and Save key (0.33)" at the end. Before: version 0.23 (build 42), 9 December 2026. Section 4.46 is new in 0.23. (Earlier: version 0.22 (build 41), 9 December 2026, section 4.45; version 0.21 (build 40), 9 December 2026, sections 4.43 and 4.44; version 0.19 (build 36), 8 December 2026 (0.18.1 was build 35; 0.18 build 34; 0.5 was build 9). Sections 4.27 to 4.40 are new in 0.19, and the lines marked (0.19) elsewhere.) Native Mac app, macOS 15 or newer. Written from the code and from the three lane reports of 0.19; every number below is the number in the code. Nothing new in 0.19 was tried by hand yet: the data tests ran and the app built, nothing more.

## 1. Purpose

A launcher that lives in the menu bar. Two quick taps on ⌘ open a bar. Typing in the bar finds apps (the owner's own "AMS …" apps first), links (web pages, pages inside apps, folders), snippets, Mac commands and Launch Mate's settings, and answers sums, units, currency and time zones. Since 0.2 it also opens web addresses, searches the web by a short word, opens CleanShot X and System Settings pages, switches day and night look, shows battery levels, tests the internet speed, and types a snippet from its own key. Since 0.3 it also finds files and folders on the Mac (a space first, `in ` for words inside, `~` or `/` to walk folders), collects several files to open or copy together, and keeps the owner's things in one file in iCloud (Documents) so a second Mac gets the same snippets, links, short names and searches. Since 0.4 it also gives any app, link, folder, web address or Apple Shortcut a key of its own, can turn Caps Lock into a Hyper key, shows a card of all those keys, and lists every Apple Shortcut in the bar. Separately, typing a snippet's keyword in any app replaces it with the snippet's text.

A personal app. It is installed straight on the Mac, not through TestFlight.

## 2. Installing and keeping it running

- `Tools/install.sh` builds from nothing (needs xcodegen), quits a running copy politely, copies the app to `~/Applications/AMS Launch Mate.app`, opens it and checks that it runs under the keeper.
- The app has no Dock icon and no window of its own at start (`LSUIElement`). Its place is the menu bar icon (0.4.1: a small rocket taking off; 0.4.2: with two four-pointed stars, upper left and lower right; 0.4.3: in colour — yellow stars (systemYellow), blue window (systemBlue), orange flame (systemOrange), the body in the text colour of the menu bar (dark by day, light by night), no longer a template image; drawn by the app as a template image in `RocketIcon.swift` — Apple's symbols have no rocket; before: SF Symbol `sparkle.magnifyingglass`), saved at position 310 so it sits right of Tidy Bar's line.
- **Open at login** (Settings › The bar) uses the Mac's login list and the keeper. It is switched on at the very first start.
- **The keeper** is a launch agent, `~/Library/LaunchAgents/com.schabbauer.AMSLaunchMate.keeper.plist`, written by the app: run at load, `KeepAlive` with `SuccessfulExit = false` (opened again after an unexpected stop, not after Quit), interactive, Aqua sessions only. The app opens with `--keeper` when the keeper starts it.
- A copy opened by hand (or by the login list) hands over to the keeper and quits, but only when Open at login is on and the app sits in an Applications folder, and never when started with `--plain`. If the keeper does not answer within 3 seconds, the copy carries on by itself.
- Switching Open at login off removes the launch agent file.
- **One copy only**: the copy that started first stays; a later copy quits. A copy opened by the keeper first waits up to 3 seconds for an earlier copy to make way.
- A polite stop from outside (SIGTERM: shutdown, an update) ends the app cleanly, like Quit, so the keeper does not reopen it.
- The first start opens Settings on Permissions, or on How it works when both permissions are already given.
- When the keys are not yet allowed, the app looks again every 2 seconds and starts watching as soon as the Mac allows it. A new permission may need a reopen; Permissions has a button for it.

**Opening the app again (0.1.1).** The app has no Dock icon and no window of its own. Opening it by name while it runs (Alfred, Spotlight, Finder) shows the settings window — on the Permissions page while Input Monitoring or Accessibility is still missing (`applicationShouldHandleReopen`).

## 3. The two permissions

| Permission | Mac's list | Needed for |
|---|---|---|
| Notice your keys | Input Monitoring | two taps on ⌘, snippet keywords (the app only listens; it changes nothing that is typed) |
| Type for you | Accessibility | erasing a keyword and typing a snippet's text, and the Lock the Mac command (sends ⌃⌘Q) |

- Permissions page: each permission with its words, the list's name, a status (green tick "Allowed" or amber triangle "Not allowed yet", looked at once a second), an "Allow…" button (asks the Mac, then opens the right list in System Settings), and "Reopen AMS Launch Mate".
- The menu bar menu shows "Allow keys and typing…" with an amber triangle while either is missing.
- Without Accessibility: a snippet keyword typed in an app changes nothing (no erasing, no typing); the Permissions page opens once per run. A snippet chosen in the bar has its text put on the clipboard instead, so it is not lost, and the Permissions page opens once. Lock the Mac opens the Permissions page.
- Password fields: the Mac lets no app read or type keys there, so snippets rest.
- (0.2) A third permission, asked by the Mac only when needed: **Automation › System Events**, for "Switch day and night look". The Mac asks once ("AMS Launch Mate wants to control System Events"). If the owner says no, the command shows an amber line "Allow AMS Launch Mate to control System Events in System Settings › Privacy & Security › Automation" and changes nothing.
- (0.2) Accessibility is also used to read the text marked in the app in front (9, New snippet from marked text).
- (0.3) File access, asked by the Mac only when needed: the first time the app writes to the Documents folder (the iCloud file, 11.1) the Mac asks once whether AMS Launch Mate may use the Documents folder; the owner says yes. File search may also make the Mac ask once for Desktop, Documents and Downloads (4.14).

## 4. The bar

### 4.1 Opening and closing

- Two clean taps on ⌘ (either ⌘ key): press, let go, press, let go. A tap may be held at most 0.3 s; the pause between the taps at most 0.35 s. Any other key, mouse click or modifier (⇧ ⌃ ⌥) in between starts again. The same gesture closes the bar.
- Also from the menu bar menu ("Open the bar") and `amslaunch://bar`.
- A floating panel that takes the keyboard without bringing the app to the front, so the app the owner was in stays in front. It sits on the screen where the mouse is, centred, its top edge 20% of the visible height below the top. Width 640 pt (780 pt in the preview look). It closes when it loses the keyboard, on Esc, or after a pick.
- The field says "Type a name, a sum or a web address — a space first finds files" (0.3; before: "Type a name, a sum or a snippet"). At the right: "⌘ ⌘" in grey, or a green "Copied" with a tick for 0.7 s before the bar closes.
- Apps are rescanned when the bar opens, if the last scan is more than 60 seconds old.

### 4.2 Keys

| Key | Does |
|---|---|
| ↑ / ⇧Tab | previous line (from the first, goes to the last) |
| ↓ / Tab | next line (from the last, goes to the first); since 0.3, Tab on an app line shows its last files and on a folder goes inside (4.14) |
| ↩ | the chosen line's action |
| ⌘↩ | the other action (see the table below) |
| click on a line | as ↩ |
| Esc | close |
| ⌘, (0.18.1) | close the bar and open the Settings window (4.26); since 0.20 on the page that fits the chosen line (4.42) |
| Esc (in Settings, 0.20) | closes the Settings window; not while a key is recorded, not with an edit sheet open (4.42) |
| ⌘F (in Settings, 0.20) | opens the Snippets page and puts the cursor in "Search all snippets" (4.42) |
| ↑ or ⇧Tab in the empty field (0.19) | bring back the last typed text, before any arrow or Tab has moved the choice (4.31) |
| ⌃⌫ (0.19) | hide the chosen app, command, System Settings, CleanShot or Apple Shortcut line (4.32); key strip "⌃⌫ Hide" |
| ⌃↩ on a file (0.19) | send it to the iPhone through AMS Hand Over Mac (4.28); key strip "⌃↩ To iPhone" only when Hand Over is installed |
| ⌘↩ on a Quit line (0.19) | force quit after asking (4.35); key strip "↩ Quit  ·  ⌘↩ Force quit" |

Up to 9 lines show. The chosen line shows "↩ " and its verb; the others show "⌘n" (n = their place in the list).

### 4.3 Kinds of lines

| Kind | Colour | Symbol | Detail (grey words) | ↩ | ⌘↩ |
|---|---|---|---|---|---|
| App | violet | the app's own icon | "Your app" for AMS apps, else "App" | Open | Show in Finder |
| Link | orange | globe (web), app.badge (page in an app), folder | the address or path | Open | Copy the address (bar shows "Copied") |
| Snippet | magenta | text.cursor | the text, line breaks as " ⏎ " | Type it | Copy the text, placeholders filled in (a {clipboard} is read; {ask} fields are left empty) |
| Command | indigo | moon, lock, trash, xmark.circle, gearshape | what it does | Run | Run |
| Answer | blue | equal.circle | the sum or conversion as typed | Copy | Copy |
| Web address (0.2) | orange (a Link line) | globe | "Open example.com" | Open in the default browser | Copy the address |
| Web search (0.2) | orange (a Link line) | magnifyingglass | "Search Google for cats" | Open the search in the default browser | Copy the search address |
| CleanShot X (0.2) | indigo (a Command line) | camera.viewfinder | what it does | Open CleanShot's own link | Open CleanShot's own link |
| System Settings page (0.2) | indigo (a Command line) | gearshape | grey words "System Settings page" | Open that page | Open that page |
| Battery (0.2) | blue (an Answer line) | battery | "Magic Keyboard — 82 %" | Copy the line | Copy the line |
| File (0.3) | olive (`Palette.files`), heading "Files" | the file's own icon from the Mac (for a file that is not there, the icon of its kind); a collected file also carries a small tray mark (`tray.full`) in the files colour | the folder the file sits in, home folder written `~`; iCloud Drive's long place reads "iCloud Drive" | Open | Show in Finder (see 4.14) |

- A short name or a snippet's typed keyword shows as a grey capsule after the title ("what you type").
- Colour of a kind shows in the Coloured groups look (headings, tinted icons) and in the preview look (tinted icons, kind word in the panel). In the Slim list the icons are grey and each line names its kind instead ("App").
- Every pick is counted (also a snippet that expands by typing) and kept in the picks file.
- Where a pick goes: an app is opened; a link is opened (web and app links by address, folders and files by path, `~` expanded); a snippet is typed into the app that had the keyboard before the bar (0.15 s after the bar closes); a command runs.

### 4.4 Ranking

For the typed text q (accents and capitals ignored, spaces at the ends cut) and a line's title n, `score` is:

| Fit | Score |
|---|---|
| n equals q | 100 |
| n starts with q | 90 − tail |
| a later word of n starts with q | 75 − tail |
| q (at least 2 letters) is the start of the words' first letters ("fs" for "Financial Steward") | 70 − tail |
| n contains q | 55 − tail |
| all letters of q in order, anywhere (only when q has at least 3 letters) | max(5, 35 − 3 × the stretch between the first and last letter beyond q's length) |
| nothing of that | 0 = not shown |

`tail` = min(9, 0.2 × (letters of n − letters of q)): a shorter name fits a little better.

A line's worth = its score, except that its short name or typed keyword (called k) can lift it: k equals q → at least 200 (always first); k starts with q → at least 85. If the base is 0, the line is not shown. Then:

- + 8 for the owner's own apps (names starting "AMS ").
- − 15 for a snippet found by its name (never below 1), so apps and links come first and a big pack of snippets cannot crowd them out. A snippet found by its keyword gets no such cut.
- + min(20, 4 × log2(1 + number of picks)).
- + 5 if picked within the last 7 days.

Lines are sorted by worth, best first; equal worth: by title, A to Z. The best 9 show; an answer takes the first place and the others 8 (`9 − 1`).

Only the title and the short name or keyword are matched, never the detail. Commands have no short name.

In the look "Coloured groups" the lines stand group by group (the group of the best line first); ↓ and ↑ follow that order.

### 4.5 Empty bar

Nothing typed: no answer; the lines that were ever picked, most picks first, then most recent, then title; at most 9.

### 4.6 The three looks (Settings › The bar)

The look is kept in the Mac's own settings for the app and applies at once, even while the bar is open. The bar starts with Coloured groups.

1. **Slim list** — one list; each line has a grey icon and, instead of its ⌘ number alone, its kind: "Link".
2. **Coloured groups** — lines gathered under a coloured heading per kind (Apps, Links, Snippets, Commands, Answer); the kind of the best line first; inside a kind the order of the ranking is kept.
3. **List with a preview** — 780 pt wide; the list on the left, a panel 300 pt wide on the right for the chosen line: icon, name, kind word in its colour, the app's path or the address or the snippet's text (up to 9 lines) or the command's words; "You type" with the capsule; "Picked n time(s)". Under both, a strip of the keys for that kind of line (for example "↩ Open · ⌘↩ Copy the address · ↑ ↓ Move · Esc Close").

### 4.7 Web address in the bar (0.2)

- Typed text counts as a web address when it has no space, and either starts with `http://` or `https://`, or has a dot followed by an ending of at least 2 letters ("example.com", "www.x.se/page", "example.com/a?b=1"). A sum such as "3.5" or "1.25" is no address (the ending must be letters).
- A line "Open example.com" shows: orange, a Link line, globe symbol, the full address in grey. When the text has no `http://` or `https://`, `https://` is added to what is opened.
- ↩ opens it in the Mac's default browser; ⌘↩ copies the full address (the bar shows "Copied").
- The line stands first when its text is a web address; other matches follow. It is not counted in the picks.

### 4.8 Web searches in the bar (0.2)

- A search has a name, a short word and an address with `{query}` where the typed words go. Ready-made: **g** Google (`https://www.google.com/search?q={query}`), **yt** YouTube (`https://www.youtube.com/results?search_query={query}`), **w** Wikipedia (`https://en.wikipedia.org/w/index.php?search={query}`), **m** Apple Maps (`https://maps.apple.com/?q={query}`), **d** DuckDuckGo (`https://duckduckgo.com/?q={query}`).
- The short word, one space, then at least one word: "g cats" shows "Search Google for cats" (orange, Link line, magnifier). The words are made safe for an address (spaces and signs encoded). The short word is matched with capitals ignored and must be exactly the typed first word.
- Only the short word typed ("g", or "g "): the line "Search Google for …" shows as a hint; ↩ on it puts "g " in the field so the owner can go on typing.
- ↩ opens the search in the default browser; ⌘↩ copies the search address.
- The searches are edited in Settings › Web searches (10). Two searches cannot have the same short word; the editor refuses to save and says which one has it.

### 4.9 CleanShot X lines (0.2)

Shown only when CleanShot X is on the Mac (bundle name `pl.maketheweb.cleanshotx`, found as an installed app) and (0.19) the switch Settings › The bar › "Show the CleanShot X lines" (key `showCleanShot`, on to begin with) is on. Under the switch, below "Sound when the speed test ends", a grey note: "AMS Hand Over Mac has its own capture lines (type capture)." Switching it off hides all nine lines and changes nothing else. Each is an indigo Command line; ↩ and ⌘↩ open CleanShot's own link (no confirmation).

| Line | Link |
|---|---|
| Capture area | `cleanshot://capture-area` |
| Capture window | `cleanshot://capture-window` |
| Capture full screen | `cleanshot://capture-fullscreen` |
| Capture previous area | `cleanshot://capture-previous-area` |
| Scrolling capture | `cleanshot://scrolling-capture` |
| Record screen | `cleanshot://record-screen` |
| Read text from the screen | `cleanshot://capture-text` |
| History | `cleanshot://open-history` |
| Hide or show desktop icons | `cleanshot://toggle-desktop-icons` |

Found by the line's title ("clean" finds all nine, because each also matches the word "CleanShot") and by extra words that are matched like a title: screenshot, capture, record, video, ocr, text, scroll, history, desktop icons. The links were checked against CleanShot's public API page on 2 December 2026; all nine exist under these names.

### 4.10 System Settings pages (0.2)

About 40 pages, each a line with the page's name and grey words "System Settings page" (indigo, Command line). ↩ opens that page with `x-apple.systempreferences:<page id>`.

Pages: Wi‑Fi, Bluetooth, Network, Displays, Sound, Battery, Keyboard, Trackpad, Mouse, Notifications, Focus, Privacy & Security, Desktop & Dock, Appearance, Accessibility, Control Centre, Wallpaper, Lock Screen, Touch ID & Password, Users & Groups, Internet Accounts, Printers & Scanners, Software Update, Storage, General, About, Date & Time, Language & Region, Sharing, AirDrop & Handoff, Login Items, Time Machine, Startup Disk, Apple Account, Siri, Spotlight, Screen Time, Headphones, Wallet & Apple Pay.

Matching is on the name, so "blue" finds Bluetooth. An ampersand may be typed as "and" ("privacy and security"). If the Mac does not know a page id (older or newer macOS), System Settings opens at its start page instead.

### 4.11 Switch day and night look (0.2)

- A command line (indigo, moon symbol) "Switch day and night look", also found by: dark, light, night, day, dark mode, appearance.
- ↩ switches the whole Mac between light and dark (asks System Events to toggle `dark mode` of `appearance preferences`). No confirmation.
- The first time, the Mac asks whether Launch Mate may control "System Events" (see 3). Without that, an amber line explains and nothing changes.

### 4.12 Battery (0.2)

- Typing "battery" or the start of it from "bat" ("bat", "batt", "batte" …) shows one blue Answer line per device with a battery; the lines come before other matches.
- Devices: the Mac itself (from the power sources of the Mac, with "charging" or "on power" added when true), and Bluetooth keyboards, mice, trackpads and headphones that report a level. AirPods show the left, right and case: "AirPods Pro — L 90 % · R 88 % · Case 60 %". A single device reads "Magic Keyboard — 82 %".
- The levels are read fresh each time the bar opens, in the background (the Mac's own `ioreg` and power-source information; nothing leaves the Mac). The bar never waits for it; lines appear when the reading is done, and the typed text decides what shows.
- ↩ and ⌘↩ copy the line (the bar shows "Copied").
- When nothing is connected that reports: one grey line "Nothing connected reports a battery right now".
- 0.9: also typed as "bluetooth" or "devices". Every connected Bluetooth device is listed (from `system_profiler SPBluetoothDataType`, with its Minor Type as the kind: "AirPods Pro (Headphones) — …"). A device without a level reads "… — connected, no level reported". Order: the Mac, devices with a level, devices without. The same name from `ioreg` and Bluetooth shows once (the reading with a level wins; `Batteries.merge`). Up to 14 lines. One reading at a time; the previous reading stays until the new one arrives.

### 4.12d Fans full for 1 minute (0.11)

- Bar command "Fans full speed for 1 minute" (id `fanfull`, finds: fan, fans, cool, full, boost, hot). ↩ posts the distributed notification `com.schabbauer.AMSFanMenu.choose` with object `full:60` (AMS Fan Menu's timed-wish contract: full speed 60 s, then Automatic). If AMS Fan Menu (`com.schabbauer.AMSFanMenu`) is not running it is opened and the wish is sent 2.5 s later. The bar closes. Nothing else is shown; AMS Fan Menu's mark turns blue. 0.11.1: a second line, "Fans full speed for 10 minutes" (id `fanfull10`, `full:600`).

### 4.12d2 iPad as extended screen (0.28)

- Two bar commands. "iPad as extended screen" (id `ipadext`, symbol ipad.landscape, finds: ipadext, ipad, sidecar, extended screen, second screen, extend) and "iPad screen off" (id `ipadoff`, ipad.slash, finds: ipadoff, ipad, sidecar, disconnect). `MacAction.Does.iPadScreen(on:)`. Data test `testIPadScreenFoundByIpadext`.
- `SidecarIO` (App/Sources/Sidecar.swift) loads the Mac's private `SidecarCore.framework`, `SidecarDisplayManager.sharedManager`. On: if `connectedDevices` has one → "<name> is already your second screen"; else `connectToDevice:completion:` with the first of `devices`; none → amber "No iPad found — is it awake, near, with Wi-Fi and Bluetooth on?". Off: `disconnectFromDevice:completion:` with the first connected one; none → "No iPad screen was on". Framework or selector missing (future macOS) → amber "This Mac cannot start Sidecar from here".
- The bar stays open with the busy note "Starting the iPad screen…" / "Stopping the iPad screen…", then flashes the answer (good: "<name> is your second screen" / "<name> is an iPad again"; error: amber with the system's words). No answer in 20 s → amber "<name> did not answer within 20 seconds". Bar already closed + error → beep. Demo mode answers without touching Sidecar.
- Extended vs mirrored is what macOS remembers for that iPad (extended by default; checked 11 Dec on his MacBook with the iPad mini: "Sidecar Display", Mirror Off).

- 0.29 additions. `ipadext` also undoes mirroring (back to extended). New bar commands: "iPad shows the Mac screen" (`ipadmirror`: connects by Sidecar if needed, then `CGConfigureDisplayMirrorOfDisplay` mirrors the built-in screen on the iPad), "Move this window to the iPad" (`ipadwin`: the window of the app you were in is moved with Accessibility to the iPad screen, shrunk to fit if larger; makes the iPad extended first if it is off or mirroring), "iPad screen left of the Mac" / "iPad screen right of the Mac" (`ipadleft`, `ipadright`: `CGConfigureDisplayOrigin`; the mouse crosses to the iPad over that edge; if the iPad is off it is turned on first as an extended screen).
- Menu bar sign: while the iPad is a Sidecar screen (extended or mirrored) a small orange iPad (rounded body, white screen, camera dot) sits at the lower right of the rocket, in place of the small star there. The menu bar width does not change. Listed in "Signs in this app".
- Brightness: "bright 40", "bri 40", "brightness 40 %" give the line "Mac screen brightness 40 %"; ↩ sets the built-in screen only (not the iPad or other screens). `bright` alone shows hint lines 25 / 50 / 75 / 100 %. Parsed by `BrightnessAsk.level(from:)`; `BrightnessAsk.asked` says the words were typed.
- Not built: iPad battery (the Mac cannot read it over Sidecar).

### 4.12d3 Desk setups (0.29)

- Model `DeskSetup` (Core/Sources/LaunchCore/Desk.swift): `id`, `name`, `iPad` (leave / extended / mirror / off), `side` (leave / left / right; only used with extended), `brightness` (optional; nil = leave alone), `apps` (each `path`, `onIPad`), `removedAt`, `changedAt`. `onIPad` only works with extended.
- Stored in `Library.desks`. `Library.currentFormat` is 4. Synced through iCloud by `SyncMerge` like keys (newest `changedAt` wins; `removedAt` removes). An older Launch Mate leaves a format-4 shared file alone.
- Settings page "Desk setups" (colour red, symbol `menubar.dock.rectangle`): name; iPad choice (Leave as it is / Extended screen / Shows the Mac screen / Off); side (Leave as it is / Left of the Mac / Right of the Mac; only for Extended); brightness (switch + slider, off = leave alone); apps (+ Add app, each with Mac screen / iPad). Remove puts a setup on the Removed page (Bring back).
- Bar: typing "desk" lists one line per setup "Desk: <name>" (candidate id `desk:<id>`) with a summary such as "iPad extended, right · brightness 60 % · 3 apps (1 on the iPad)", plus "New desk setup" (`desk:new`, opens the page).
- ↩ runs the setup in order: iPad, side, brightness, open the apps, then move the iPad apps' windows (waits up to 10 s per app for its window). The bar shows "Setting up Desk: <name>…", then "Desk: <name> is ready", or in amber the step that failed.

### 4.12d4 Window places in desk setups (0.30)

- Model (Core/Sources/LaunchCore/Desk.swift): `DeskSetup.Place` enum (`leave`, `full`, `leftHalf`, `rightHalf`, `leftThird`, `rightTwoThirds`, `remembered`), default `leave`. Each desk app gets `App.place` and `App.frame` (`[x, y, width, height]`, 0…1 parts of the screen's `visibleFrame`, bottom-left origin, 3 decimals; only used with `remembered`). File format stays 4. Old setups decode with `place = leave`, so they behave as before.
- Sizes use the screen's `visibleFrame` (below the menu bar, beside the Dock). `Place.rect(in:remembered:)` turns a place into a rectangle in a given visible frame; `Place.parts(of:in:)` turns a window rectangle into the 0…1 parts.
- Works on the Mac screen and, for apps with `onIPad`, on the iPad screen.
- Editor: each app has a "Place" menu: Where it opens (leave) · Full screen · Left half · Right half · Left third · Right two thirds · As you placed it.
- Button "Use how the windows are now": for every app of the setup that is open, reads its window's frame (Accessibility), finds the screen it is on (Mac or iPad, sets `onIPad`), stores `frame` as parts of that screen's visible frame, and sets `place = remembered`. Apps that are not open keep their place and frame; the editor lists them by name. Needs the Accessibility permission (Settings › Permissions).
- Running the desk (↩ on "Desk: <name>"): after opening the apps, each app with a place other than `leave`, or with `onIPad`, waits up to 10 s for its window, then all its windows are put in their place on the chosen screen.
- Bar summary also counts placed apps, e.g. "iPad extended, right · 3 apps (1 on the iPad, 2 placed)".

### 4.12e AMS Hand Over Mac lines (0.18)

- Six bar commands, all found by the same words: capture, screenshot, hand over, handover, quick mark (not single words such as mark, area, shot, snip: they would stand above apps starting with them). Order, always: 1 "Capture area" (`handovercapture`, camera.viewfinder, link `amshandover://capture/area`), 2 "Open AMS Hand Over Mac" (`handoveropen`, tray), 3 "Capture window" (`handoverwindow`, macwindow, `…/window`), 4 "Capture full screen" (`handoverfull`, rectangle.dashed, `…/full`), 5 "Text capture" (`handovertext`, text.viewfinder, `…/text`), 6 "Repeat last area" (`handoverrepeat`, arrow.counterclockwise, `…/repeat`).
- Order is guaranteed by `Candidate.rank` (1 to 6, 0 = none): at equal worth a ranked set stays together in rank order, ahead of unranked lines; and for other typed text the ranked lines swap only among the places they win anyway (`Ranking.results`). No score changes. A line the owner has picked before is left where its picks put it.
- A capture line: if `NSWorkspace.urlForApplication(toOpen: link)` finds an app, opens the link (AMS Hand Over Mac 0.20+ waits a moment itself so the bar is gone before the screen dims). If none does (older Hand Over), it opens the app by bundle id `com.schabbauer.AMSHandOverMac` instead. No error box. The bar closes.
- "Open AMS Hand Over Mac": `openApplication` by bundle id; a running app shows its window. Not installed: nothing happens (like AMS Fan Menu missing).
- (0.19) Amber states (`HandOverStatus`, `HandOverTies.swift`). Hand Over not on the Mac: all six lines show the detail "AMS Hand Over Mac is not on this Mac" in amber, and ↩ beeps (nothing opens). Hand Over older than 0.20 (`capture` = "0.20", compared as dotted numbers; test `testHandOverVersionCompare`): the five capture lines show in amber "Needs AMS Hand Over Mac 0.20 or newer — opens the app instead" (↩ still opens the app, as before); "Open AMS Hand Over Mac" is not amber. The amber is a detail colour only; no new mark. The amber text does not show in the preview pane.
- With CleanShot X present its lines ("CleanShot: Capture area" …, detail "CleanShot X") follow the six. No new mark or colour; no check link. Data test `testHandOverLinesKeepTheirOrder` (with and without CleanShot).

### 4.12c Self-check, log and warning (0.10)

- Settings page "Self-check" (id `selfcheck`, graphite). Rows: Permissions, Two ⌘ taps and snippet keywords, Hyper key (Off when the switch is off), Keeper (Off when "Open at login" is off), Your file, iCloud file, The last run, Listener restarts. Marks: Fine (green), Look at this (amber), Off (grey). Refreshes every 2 s; "Check now" runs `checkAlive` on both listeners.
- Log: `health.log` in the data folder. Lines "yyyy-MM-dd HH:mm:ss  text". Written for: start (with version), normal quit, "The last run ended unexpectedly" (a `running.flag` file written at start and removed at a clean quit), a listener revived or rebuilt, a tool stopped after its time limit, a crash (uncaught exception, or signal SEGV/ABRT/ILL/BUS/TRAP: one line, then the Mac's own handling). Trimmed to 400 lines (`HealthRule.trimmed`), roughly once per 100 writes.
- Warning: each revive stores its time (defaults `listenerRestarts`); more than 3 within 24 h (`HealthRule.shouldWarn`) shows a red line in the bar and in the menu until "I looked" (Self-check) clears the list.
- Test copies use their own data folder for the log.

### 4.12b Hardening (0.9)

- Every external tool runs through `Shell.run(tool, args, seconds:)`: standard input closed, output read to the end, the tool terminated when the time limit passes (pmset 5 s, ioreg 8 s, system_profiler 12 s, shortcuts 15 s, launchctl 10 s, hidutil 5 s, networkQuality 60 s).
- Key-listener watchdog: every 5 s and 2 s after wake from sleep, `KeyTap.checkAlive` and `HyperTap.checkAlive` test that the event tap is valid, enabled and still permitted; a disabled tap is enabled again, an invalid one or one without permission is rebuilt. HyperTap also clears the held Hyper state and swallowed keys.
- Already in place and unchanged: the file is written atomically; a safety copy before each change and one dated copy per day for 30 days; an unreadable file is set aside, never overwritten; an empty library never replaces a good one; the keeper restarts the app after a crash; only one copy runs.

### 4.13 Internet speed test (0.2)

- A command line (indigo, speedometer symbol) "Internet speed test", also found by: speed, internet, speedtest, network speed.
- Since 0.15: ↩ on the command (and on any speed result line) closes the bar and opens the Speed window (4.13c); the test no longer runs inside the bar and no alert is shown. Before 0.15 (0.2-0.14): ↩ ran the Mac's own `networkQuality` tool (about 20 seconds) in the bar with a grey line "Testing… about 20 seconds", then blue lines "Download 245 Mbit/s", "Upload 38 Mbit/s", "Responsiveness: High" (Low, Medium, High), ↩ copied a line, and an alert showed the result if the bar was closed. Nothing else is installed; the test talks to Apple's test servers.
- The last result is kept in memory (and in the picks-style file `speed.json`). Typing "speed" still shows it (since 0.15 only as lines to look at; ↩ opens the window) as three answer lines with the time of the test as grey words ("Tested 14:32"), above the command line. If the test fails (no network, the tool missing), a red line says "The speed test could not run".

### 4.13b Network lines (0.14)

- Typing ip, wifi, net, network, ping or address (found by those words) shows blue Answer lines. Before 0.14 only the speed test (4.13) existed; it is unchanged.
- The lines are read in the background by `NetworkReader` (App/Sources/MacExtras.swift) through `AppModel.readNetwork`; the rules are in `NetworkInfo` (Core/Sources/LaunchCore/Extras.swift). A read takes about 10 seconds and is cached for 30 seconds.
- Lines: Wi-Fi signal word with dBm (Excellent, Good, Fair, Weak); Wi-Fi line (standard, channel, speed in Mbit/s); "This Mac: <local IP>"; "Public: <address>"; "Ping: N ms" (3 pings to 1.1.1.1, "3 of 3 answered").
- The Public address is asked once from api.ipify.org; nothing else is sent. The Wi-Fi network name is not shown (macOS hides it from apps). ↩ on a line copies it.
- Tests: 110 rule tests (1 new for `NetworkInfo`).
- 0.16 adds: "Router: <address>" (the gateway the Mac uses), "DNS: <address>" (the server that looks up web addresses) and "DNS answer: N ms" (one lookup of a made-up name with `dig`); the bar's Ping line detail starts with the verdict word (4.13c); the bar's Download and Upload lines put the verdict word before "Speed test at …". Before 0.16: five lines, no router or DNS lines.

### 4.13c Speed window (0.15, 0.16, 0.16.1, 0.16.2, 0.16.3, 0.17, 0.17.1)
- 0.17.1 Place: each log entry has `place` (text you type or pick in the comment sheet, now "Place and comment"). Saving a place stores it in UserDefaults `speedPlaces` under the test's router address and fills it into every earlier entry with the same router and no place; a new test on that router starts with it; an empty place removes the router's name but leaves earlier entries. The CSV has a new column "Place" after "Wi-Fi details" (19 columns). Before 0.17.1 no place.
- 0.17 speed log: every finished test is added at the top of `speed-log.json` (Application Support/AMS Launch Mate, atomic write, never trimmed; ISO dates). Entry = date, download, upload, responsiveness, then (filled ~10 s later by `NetworkReader.read()` + CoreWLAN) ping ms, DNS answer ms, Wi-Fi signal dBm, Wi-Fi lines, router, DNS server, this Mac's address, public address, connection, and a comment. Connection = "Mobile modem (SIM card)" when the router address equals AMS SimCard Menu's `modemAddress` (its defaults, else 192.168.188.1, only if its state.json exists), else "Wi-Fi or other network"; for the modem the SIM plan and start day come from SimCard Menu's state.json `package` and the signal bars from now.json (read only). Unreadable or missing fields stay empty. The 10 records of 0.15-0.16 (UserDefaults `speedHistory`) are brought over once as entries with only the two speeds. Before 0.17: last 10 only, two numbers.
- History box: count line, last 10 rows (mark, date, speeds, speech bubble if commented, second line = SIM modem · plan / Wi-Fi, dBm, comment), a click opens a comment sheet (Cancel/Esc, Save ⌘↩, Return = new line). "Remove history" asks first and clears the log on this Mac only. "Export all to iCloud" writes `Documents/03 Home/02 IT/01 SW/AMS Launch Mate/speed-history.csv` (UTF-8 with mark, comma, quotes when needed, oldest first, 18 columns (19 from 0.17.1, with Place after Wi-Fi details): Date, Time, Download Mbit/s, Upload Mbit/s, Responsiveness, Ping ms, DNS answer ms, Wi-Fi signal dBm, Wi-Fi details, Connection, SIM card plan, SIM card started, Modem signal bars (0-5), Router, DNS server, This Mac, Public address, Comment), replacing the file each time; the Wi-Fi name is not available (macOS hides it).
- 0.16.3: Settings › The bar has a switch "Sound when the speed test ends" (UserDefaults `speedSound`, default on; off = silent, before 0.16.3 always on). The first click or drag on any graph shows "Stays 4 seconds, then the newest value comes back." under that graph until the hold ends; afterwards `graphHintSeen` is set and it never shows again. Hover alone shows no hint.
- 0.16.2: (1) when a test starts or ends while the window is open, a dotted line labelled "start" / "end" is drawn on every graph at that moment (seconds ago from a one-second tick count; gone after 60 s). (2) Pointer over a graph, or click/drag: a dot and vertical line at the nearest second and the top right shows "N s ago: value" (or "now"; "no answer" for a gap); a click/drag holds 4 s, hover ends with the pointer. Before: only the newest value. (3) System sound "Ping" when a test ends with a result, "Basso" when it gives none; played by the app, so also with the window closed; no switch. Before: silent.
- 0.16.1: while a test runs the window shows "Testing… N s of about 20 s" (N counts from the moment the test starts, updated twice a second) and a progress bar that stops at 20; after 20 s the text reads "Testing… N s (a little longer than usual)". After a test the caption reads "Speed test at HH:MM:SS · N s ago" (minutes and seconds under an hour, then hours and minutes), updated every second. Each graph has dashed lines at 10, 20, 40 and 50 s ago, a solid faint line at 30 s, and a label row "60 s ago / 30 s ago / now". Before 0.16.1: no timer, caption without seconds, no time marks.

- Opened by `AppDelegate.openSpeedWindow` from ↩ on the "Internet speed test" command or any speed result line; the bar closes. Code: App/Sources/SpeedWindow.swift (history in `AppModel.speedHistory`, network reads in `NetworkReader`, MacExtras.swift); the sampler is `LiveSpeed` and the verdicts are `SpeedVerdict` (Core Extras.swift).
- Window "Internet speed", 500 wide and 720 tall since 0.16 (before: 480 wide), scrolls, a Close button, Esc closes. One window at a time.
- Top: the last test (Download, Upload, Responsiveness, time of the test) and a full-colour blue button "Run speed test" (`networkQuality`, about 20 seconds). The first opening starts a test by itself; a second start while one runs is ignored.
- Box "What it means" (0.16): `SpeedVerdict` gives Ping, Download, Upload, Wi-Fi signal and Web address lookup (DNS) each a mark, a word and one plain sentence, plus one overall sentence "In short: …". Words and marks: Very good and Good = green tick, So-so = amber triangle, Bad = red cross in an octagon (`xmark.octagon`). Limits: Ping (middle of the last 8 pings) under 30 ms very good, under 60 good, under 120 so-so, 120 or more bad; Download 100 Mbit/s or more very good, 25 good, 8 so-so, less bad; Upload 20 / 5 / 2; Wi-Fi signal -55 dBm or stronger very good, -67 good, -75 so-so, weaker bad; DNS under 30 ms very good, under 80 good, under 200 so-so, else bad. While a test runs, Ping says to wait (a busy line always answers slower). Download and Upload come from the last test. A rough-guide line stands under the box.
- A box with the network lines (4.13b): Wi-Fi signal, Wi-Fi details, This Mac, Public, Router, DNS, DNS answer, Ping.
- Five live line graphs of the last 60 seconds, one sample per second: Ping to 1.1.1.1 (magenta, ms, a gap when no answer); Wi-Fi signal (violet, dBm, scale -95 to -30); Download now (blue, Mbit/s) and Upload now (brown, Mbit/s), both from the byte counters of all network ports en0 and en1 (all traffic of the Mac, so a running test shows as a big hill); Web address lookup (olive, ms, one `dig` of a made-up name a second). Before 0.16: four graphs, Ping green, Upload orange. Green, amber and red now mean only a verdict.
- Button "Trace the way" (0.16): `traceroute` to 1.1.1.1, at most 12 hops, about 10 seconds; one line per hop: address and ms, or "no answer". A note says one "no answer" is often normal and a long run means a break.
- "Earlier speed tests" (0.16): the last 10 tests, each with date, ↓ and ↑ in Mbit/s and a verdict mark by the weaker of download and upload; kept on this Mac only (`AppModel.speedHistory`, not in the shared file); button "Remove history" clears it.
- Sampling runs only while the window is open and stops when it closes. 111 rule tests (0.16: 1 new for `SpeedVerdict`; 0.15: 1 new for `LiveSpeed`).

### 4.14 File search (0.3)

Kind "File", colour olive (`Palette.files`), heading "Files" in the Coloured groups look. Nothing is sent anywhere: the bar only reads Spotlight's list (the Mac's own file index). For Desktop, Documents and Downloads the Mac may ask once whether Launch Mate may read them.

**Modes**

| Typed | Shows |
|---|---|
| a space, then part of a name (" invoice") | files and folders from the whole Mac whose name fits (Spotlight's list), up to 9. Order: best name fit first, then last opened first |
| `in ` and words ("in tax return 2026") | files that have those words inside (Spotlight's content search), up to 9 |
| `~` or `/` first ("~/Doc") | walking through folders. `~/Doc` lists what in the home folder starts with Doc. After a `/` (for example `~/Documents/`) the content of that folder is listed, and typing after it narrows the list. `~` stands for the home folder |
| ⇥ on an app line | that app's last files (see below) |

- Files do not mix with the other lines: while the typed text asks for files (a space first, `in `, `~` or `/`), only file lines are shown (or one grey hint line, "Searching…" while the search runs, or "No file found").
- Folders are shown beside files (a folder found by Spotlight must not be an app or other package). Hidden things (a name starting with `.`) are never shown, except when walking through folders and a `.` is typed first. Never shown either (`FilePlace.isNoise`): what is inside an app, a Photos library or an Xcode project, `node_modules` and `DerivedData` folders, and the Mac's own Library (but not `Mobile Documents`, i.e. iCloud Drive, and `CloudStorage`). Spotlight is asked over the whole Mac (the local computer scope), sorted by last use; at most the first 1,500 finds are looked at, a search still running after 3 seconds is cut and what was found by then is used, and a short pause of 0.12 s after typing keeps each letter from starting its own search.

**Keys on a file line**

| Key | Does |
|---|---|
| ↩ | Open |
| ⌘↩ | Show in Finder |
| ⌥↩ | Copy the path (the bar shows "Copied") |
| ⌘Y | Look at it: Quick Look, a preview without opening the file (the Mac's own Quick Look panel, shown above the bar; it closes with Esc or its close button, and then the bar has the keyboard again; a file that is not on this Mac shows the note "Not on this Mac"; when the bar closes, the app the owner came from gets the keyboard back) |
| ⇥ | Go inside (folders only): the folder's content is listed |
| ⌥↑ | Collect (see 4.15) |

A strip under the lines shows the keys of the chosen line, in all three looks and for every kind of line (not only files). For a file it reads "↩ Open · ⌘↩ Show in Finder · ⌥↩ Copy path · ⌘Y Look at it · ⌥↑ Collect", with "· ⇥ Go inside" added for a folder.

**An app's last files.** On an app line, ⇥ shows the last files that app opened, read from the Mac's own list of recent files: `~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/<bundle id>.sfl*` (the ending differs between macOS versions: `.sfl4`, `.sfl3` and `.sfl2` are tried in that order, the first one that can be read is used; the file name is the bundle id in lower case). The app's name stands in a capsule left of the field; typing narrows the list; Backspace in the empty field goes back to the apps. Nothing is written to that list. Only files that still exist are listed, newest first, at most 9. When the list cannot be read or is empty, one line says "No last files known for <app>".

### 4.15 Collecting files (0.3)

- ⌥↑ on a file line puts that file in the collection. Pressing it again on a file already collected takes it out again. The note in the bar says "Collected" or "Taken out"; a collected file's row carries a small tray mark in the files colour (help text "In the collection").
- A line under the field says "2 collected: a.pdf, b.pdf" (the count and the first three file names; a longer list ends with ", …"; the line has the tray mark and the files colour).
- With the field empty, and while the collection is not empty, the bar offers five lines: **Open all 2**, **Show all 2 in Finder**, **Copy the 2 files** (the files themselves go on the clipboard, to be pasted into Finder or a mail), **Copy the 2 paths**, **Empty the collection**. The number is the number collected.
- The collection is emptied after one of these is used. It lives only in memory: it stays until one of the five lines is used or the app quits; it is not kept across a quit.
- Needs no extra permission.

### 4.16 Apple Shortcuts (0.4)

- Every Apple Shortcut of the Mac is a line: kind Command (indigo, heading "Commands" in the Coloured groups look), symbol `square.2.layers.3d`, the Shortcut's name as title and grey detail "Apple Shortcut". The line's id is `shortcut:<name>`.
- Found by the name, and by the extra word "shortcut" (so "shortcut" lists them all). Matching is as for any title (4.4).
- ↩ runs it (`shortcuts run "<name>"`); the bar shows "Running…" for a moment. ⌘↩ opens it in the Shortcuts app to change it (`shortcuts://open-shortcut?name=…`, the name made safe for an address).
- The list comes from the Mac (`shortcuts list`, one name per line; names are trimmed, repeats left out, sorted by name with capitals ignored). It is read in the background when the bar opens, at most once a minute; the bar never waits for it. Nothing is sent anywhere.
- A Shortcut can also get a key of its own (7.1). The strip of keys under the lines for such a line reads "↩ Run · ⌘↩ Change it in Shortcuts".
- A Shortcut that asks for input shows its own windows (see 15).

### 4.17 Timer (0.5)
Typing `timer ` and a number makes one blue answer line (symbol `timer`): "Start a timer for 3 minutes", Return key label "Start". Rule `TimerAsk.seconds`: a bare number = minutes (decimals allowed, comma too: `timer 1,5` = 90 s); endings `s`/`sec`/`secs`/`second(s)`, `m`/`min`/`mins`/`minute(s)`, `h`/`hr`/`hrs`/`hour(s)`; at least 1 second, at most 24 hours; 0 or anything else gives no line. Return starts it: the bar says "Timer set: 3 minutes" and closes. While timers run, the flame of the rocket stretches and shrinks slowly (the rocket itself stays still; a sine wave, one breath every 2.4 s, redrawn every 0.06 s, the flame between 0.45 and 1.45 times its length) and the menu bar icon shows the time left of the next one beside it (11 pt digits of equal width, left aligned, the item a fixed 56 pt wide — 76 pt from one hour on — so the menu bar never shifts; m:ss, h:mm:ss from one hour; refreshed every second; timers end by the wall clock, so after sleep they still end on time). The empty bar lists running timers first. At the end a borderless, rounded window (60 % of the screen wide, 66 % high, corner radius 12 % of its short side, white 10 pt frame, transparent corners) blinks between bright green (0.1, 1.0, 0.2) and pale green every 0.45 s with two bell symbols, a large timer symbol, "Timer finished", "Time is up: 3 minutes" and a white OK capsule with a tick, above all windows on every desktop; the system sound Glass (Ping if missing) plays at the start and every 6 beats; a click or any key closes it. Typing `tim` (3 letters or more of "timer") or a timer ask also lists running timers ("Timer ends at 17:05 — 2 minutes 10 seconds left", detail "↩ stops it", key label "Stop"); with none running, `timer` alone shows a grey hint line. (0.19) Timers are kept in `timers.json` in the data folder (4.33), so quitting no longer ends them. Bare lengths start a timer without the word: `10m`, `30s`, `2h`, `1.5h`, `90 sec`, `10 min`; a bare number alone gives nothing, and `5 m in ft` or `10 min in s` stay conversions. Fixed old bug: `timer 2 hours`, `timer 2 mins` and `timer 3 minutes` never parsed before (the endings were listed, but the words were not matched); all now start a timer.

### 4.18 Launcher key (0.6)
Settings › The bar, row "Launcher key" (identifiers `launcherKeyChange`, `launcherKeyOff`): one extra key that toggles the bar, like two taps on ⌘, which keep working. Stored in the Mac's own settings (`launcherKey` as a `HotKey`, `launcherKeyLetter`); off until chosen. Registered through the same hot-key service as the snippet picker (`GlobalKey` number 2, no permission needed); a key another app owns gives the amber line "Another app uses … already (Spotlight or Alfred?)". It needs ⌘, ⌃ or ⌥. Space (key code 49) is allowed and shows as `⌘Space`. ⌘ Space belongs to Spotlight until its key is switched off (System Settings › Keyboard › Keyboard Shortcuts › Spotlight).

### 4.18b Settings window position (0.8.3, 0.17.2)
- `AppDelegate.fitOnScreen` pulls the whole window inside the visible area of the pointer's screen: at open, 0.4 s after open, and at every end of a size change (not during a live drag). Before 0.17.2 only at open, so a page that widened the window left it past the screen edge.

### 4.19 AMS apps group (0.7)
`AMSApps` (Core/AMSApps.swift). Group `ams-apps`, red, group prefix `ams`; one snippet per app named "AMS …" (id `ams-app-<words>`, text = the name, `auto` on). Keyword = two letters: first letters of the first two words, else the first free of (w1[0]+w2[1], w1[1]+w2[0], w1[0]+w1[1], …); one-word names use their first two letters. Always two letters so no keyword is the start of another; a typed word that is already taken by any active snippet is skipped. `sync` runs after every scan of the apps (not in the demo/test copy): adds a snippet for each installed "AMS …" app that has none (names with "(" ignored), never re-adds a removed one (it looks at removed lines too), never edits a line, gives a keyword to bar-only lines in the group from before 0.7, restores an empty group prefix to `ams`. A removed group is left alone. iPhone-only apps are not found on the Mac. Tests: AMSAppsTests.

### 4.20 Own settings line (0.7.1)
Command `ownsettings` (`MacAction.ownSettings`, first in `MacAction.all`): title "Settings — AMS Launch Mate", found by sett, settings, preferences, launch mate; ↩ closes the bar and opens the Settings window.

### 4.21 Scrolling list (0.8)
`AppModel.maxLines` = 40 (was 9) caps the lines of the bar, the snippet picker and file lists (`Ranking.results`, `FileRanking` default limit 40). `BarView.scrolling` wraps the list (all three looks; in Preview only the list, not the preview pane) in a vertical ScrollView, `maxHeight` 340 (about nine lines), height fits the content when shorter. Each row has `.id("barRow-<index>")`; a change of `state.selected` scrolls to it. 

### 4.24 Learning per typed word (0.13)
`Uses.byWord` (picks.json, optional key, old files still read) counts picks per "typed word + line id" (`Uses.note(_:typed:)`, typed word = plain text, trimmed). `Ranking.worth` adds, for the typed word, min(60, 12·log2(1+count)) + 10 if picked in the last 7 days, on top of the general habit (4.22). A word with no picks of its own uses the longest shorter start that has some ("ma" → "m"); once anything was picked after the exact word, only those lines get the bonus. Empty bar unchanged. Test: `testPickAfterTypedWordGoesFirstForThatWord`.

### 4.25 Two colons count as one (0.17.3)
`Match.oneColon` turns two or more colons at the start of the typed text into one ("::thumb" → ":thumb"); text without a double colon at the start, and colons alone ("::"), are unchanged. `Ranking.worth` takes the better of `Ranking.fit` for the text as typed and for the one-colon form, so the Emoji Pack (names and keywords like ":thumbs up:") is found by "::thumb", ":thumb" and "thumb", and a keyword that really starts with "::" (group prefix of Dynamic Content) still fits exactly as typed. Habit and per-word bonuses (4.22, 4.24) use the text as typed. Test: `testTwoColonsFindWhatOneColonFinds`.

### 4.26 ⌘, opens Settings (0.18.1)
Before (0.18): with the bar open, ⌘, did nothing; Settings was reached from the menu bar rocket › "Settings…" or by typing "settings" and pressing Return. Now: ⌘, in the open bar closes the bar and opens the Settings window, the same window as the menu's "Settings…", on the page it last showed. It works whatever is typed and whichever line is chosen. On screen: at the right end of the key strip under the list ("↩ Open · ⌘↩ Show in Finder · …") there is always a small gear with the words "⌘, Settings" (accessibility identifier `barSettings`); a click does the same as the key. The strip shows only while the list has lines, as before. Code: the strip button and the key both call the callback `BarController.onSettings`. Check link: `amslaunch://key/settings` does what ⌘, does in the open bar (section 12).

### 4.27 Weeks and dates (0.19)
Answer lines (blue, symbol of the other answers; ↩ copies; found in `Calc` ahead of the old rules). Today in the examples is Tue 8 Dec 2026.
- `week` gives "Week 50 · Mon 7 Dec – Sun 13 Dec". `w12`, `week 12`, `vecka 12`, `v 12`, `v12` give "Week 12 · Mon 16 Mar – Sun 22 Mar 2026"; `week 12 2027` picks the year.
- A date gives "Thursday 24 December 2026 · week 52 · in 16 days" (or "· today", "· 37 days ago"). Forms: `24 dec`, `24/12`, `2026-12-24`, `24.12.2026`, `24 december 2026`. A slash date needs a two-digit day and a two-digit month (`10/2` stays the sum 5); a dotted date needs the year.
- `days until 24 dec` gives "16 days" with the grey detail "Tue 8 Dec 2026 to Thu 24 Dec 2026"; `days to`, `days since` and `days between` also work.
- Sums with a date: `today + 6 weeks` gives "Tuesday 19 January 2027 · week 3 · in 42 days"; `24 dec + 10 days`; `15 mar - 3 months`.
- Swedish and German words are read too. Every old answer is unchanged (a data test compares them).
- Time zones (0.19): every zone the Mac knows is found by its city, such as "15:30 in Kuala Lumpur" gives "22:30 Kuala Lumpur"; also Ho Chi Minh and Dar es Salaam.

### 4.28 Send to the iPhone (0.19)
- ⌃↩ on a file line sends it through AMS Hand Over Mac (the app stays in the background). The bar shows a green tick note "Sent to the iPhone" for 0.7 s. A folder, a missing Hand Over or any other line: a beep, nothing sent. Key strip: "⌃↩ To iPhone" is added to a file line only when Hand Over is installed (`HandOverApp.isInstalled`).
- Collection (4.15): a new line after "Copy the N paths", before "Empty the collection": "Send all 2 to the iPhone" (one file: "Send it to the iPhone"), symbol `iphone.and.arrow.forward`, id `collect:sendToPhone`, grey detail "Through AMS Hand Over Mac", or "1 folder is left out" when folders are in the collection.
- Code: `HandOverTies.swift` (Core and App). Test `testHandOverVersionCompare`.

### 4.29 What the iPhone sent (0.19)
- The words `received`, `from iphone`, `handed over`, or `rec…` (3 letters or more) list the newest files in `~/Downloads/Hand Over` (the day folders and the top level). The whole word ranks first; a 3-letter start comes after better fits.
- Detail: "Today 14:05 · Downloads › Hand Over", "Yesterday 09:10 · …", "6 Dec 14:05 · …".
- Nothing there: grey line "Nothing received from the iPhone yet (Downloads › Hand Over)".
- Not in the demo copy. Tests `testReceivedLinesOrder`, `testWhatCountsAsReceived`.

### 4.30 Translate (0.19)
- `sv thank you` gives "tack", grey detail "English → Swedish"; ↩ copies ("↩ Copy the translation"). Meanwhile the line "Translating…" (detail the language). The first word must be exactly lowercase `sv`, `en` or `de`. The Mac's own Translation does it, on this Mac; nothing goes to a service of ours (`Translate.swift`).
- Same language: the words stay, grey "Already Swedish" (id `translate:same`).
- Language not downloaded: amber line with an amber triangle "Swedish is not downloaded for translation — System Settings › General › Language & Region › Translation Languages" (id `translate:missing`); ↩ opens Language & Region.
- Failure: amber "The Mac could not translate that", grey "Try other words" (id `translate:failed`).

### 4.31 The last text (0.19)
- The text in the field is saved when the bar closes after a pick or Esc (`lastBarText` in the Mac's settings, this Mac only). With the field empty, ↑ or ⇧Tab before any arrow or Tab fills it. At the right end of the field the grey hint "↑ last: invoice 2026" shows instead of "⌘ ⌘"; the text is cut to 24 letters and then "…" (`BarLane.hintLimit`). Not in the snippet picker and not in the list of last files.

### 4.32 Hide a line (0.19)
- ⌃⌫ hides the chosen app, command, System Settings, CleanShot or Apple Shortcut line (`HiddenLines.canHide`; test `testHiddenLinesAreFilteredAndOnlyMacLinesCanBeHidden`). Never the line "Settings — AMS Launch Mate" or "Launch Mate settings". Note on screen 1.2 s: "Hidden — bring it back in Settings › Removed". Key strip adds "⌃⌫ Hide" before "Esc Close".
- Kept in `hidden.json` in the data folder (11); this Mac only, not in the iCloud file. Settings › Removed has a new top section "Hidden from the bar" (heading in the Removed colour; it shows only while something is hidden): per row the symbol `eye.slash`, the kind, the name and "Bring back".

### 4.33 Timers kept (0.19)
- Running timers are written to `timers.json` in the data folder and come back at the next start. One that ended less than 12 hours ago while the app was closed shows the finished window (4.17) with "It ended at 14:05, while AMS Launch Mate was closed." Only the latest one shows; older ones are dropped, as are all older than 12 hours.

### 4.34 Add to PARAGON (0.19)
- `todo`, `task` or `td` and words (`todo buy milk`) give the indigo Command line "Add to PARAGON: buy milk" (symbol `checklist`, key label "↩ Add to PARAGON"), detail "Goes to PARAGON's inbox". ↩ opens `amspara://capture?text=…` without bringing PARAGON forward and shows a green tick note "Sent to PARAGON" for 0.7 s.
- PARAGON missing: the detail is amber "PARAGON is not on this Mac" and ↩ beeps.
- `todo` alone: a hint line "todo, then what to do — it goes to PARAGON's inbox". The line is not counted in the picks (4.4).

### 4.35 Quit an app (0.19)
- `quit` lists the apps with a Dock icon, the most recently used first; `quit saf` gives "Quit Safari" (detail "Open now"; id `quit:<bundle id>`; symbol `xmark.circle` only when the app's own icon is gone). Never Launch Mate or Finder. Key strip "↩ Quit  ·  ⌘↩ Force quit". ⌘↩ asks "Force quit Safari?" with "Unsaved changes are lost." and the buttons Cancel and Force quit.
- Different from "Quit all apps" (section 8), which stays.

### 4.36 Restart, shut down, log out, eject, mute (0.19)
- "Restart the Mac" and "Shut down the Mac" (detail "The Mac asks first, with a countdown"), "Log out" (detail "The Mac asks first"): the Mac's own dialogs; Launch Mate asks nothing itself.
- "Eject all disks" (detail "External disks and disk images"): note "Ejected 2 disks" (one: "Ejected 1 disk"), "No disks to eject", or amber "Could not eject <name> — it is in use".
- One line "Mute" or "Unmute" (detail "Switches the sound off" / "The sound is off now"; symbol `speaker.slash`) follows the sound's state and flashes "Muted" or "Unmuted" ("Could not change the sound" if it fails). Found by mute, unmute, sound, volume, silence, audio, quiet.
- Test group `Commands2Tests` (6 tests).

### 4.37 Bluetooth connect (0.19)
- `connect air` gives "Connect AirPods Pro" (or "Disconnect …"); `connect` or `disconnect` alone list the paired devices (symbol `dot.radiowaves.left.and.right`). Nothing fits: "No paired Bluetooth device fits"; while the list is read: "Looking at the Bluetooth devices…".
- The note: grey "Connecting…" / "Disconnecting…", then green "Connected" / "Disconnected", or amber "Could not connect — is it switched on and near?" (or "Could not disconnect"). Limit 10 seconds. The Mac asks for the Bluetooth permission on first use.

### 4.38 The bar's note (0.19)
- The one-line note in the bar now has three looks: green tick (it worked; closes after 0.7 s), grey with "…" (still going, stays), amber (did not work; closes after 2 s; `tone: .warn`). On a line, the detail text can be amber (4.12e, 4.34, 4.36).

### 4.39 Snippets found by their words (0.19)
- Words inside a snippet's text (3 letters or more) find it, only when nothing else matched, and always below any name or keyword match. Test `testWordsInsideSnippetTextFindItBelowNameMatches`. (Section 15's old limit "matching is on titles only" no longer holds for snippets.)

### 4.40 Backspace undoes a snippet (0.19)
- Settings › Snippets, under the Alfred notes: switch "Backspace right after a snippet brings the keyword back" (changed in 0.23: now inside Options, see 4.46) (key `undoExpansion`, on to begin with). Only for a keyword expansion without {cursor} or {ask}; the very next key must be a plain Backspace; the keyword typed back does not expand again. The Alfred warning (6.9) is not affected. Test `testBackspaceAfterExpansionUndoesOnlyPlainKeywordExpansions`.

### 4.41 ⌘W line in Settings (0.19.1)
Before (0.19): at the bottom of the Settings list (200 pt wide) only the grey "Version 0.19 (36)" stood; nothing on the screen said which key closes the window, and ⌘W leaned on the standard main menu that the SwiftUI app start installs (File › Close). Now: under the version stands a second small grey line "⌘W: close this window" (accessibility identifier `closeHint`; the version line got the identifier `versionLine`). It is under the version, not beside it, because both on one line need about 235 pt and the list is 200 pt wide. Check link: `amslaunch://closekey` sends a ⌘W key event through the app to the window that has the keyboard (section 12). "Signs in this app" has the new sign ⌘W (section 14). The key itself (0.19.1): a local key monitor set at app start (`AppDelegate.closeKey`) takes ⌘W (key code W, ⌘ alone) when the event's window is titled and closable, is no panel, is no sheet and has no sheet on top, and calls `performClose` — so the Settings window and the Speed window close by the app itself, whether or not the standard menu acts for a menu-bar app; every other ⌘W passes on untouched. If no window has the keyboard, the check link sends the event to the open Settings window.
Guide picture (0.19.1): the How it works part "Hand Over and the iPhone" has its picture again (`guide-handover`, day and night). Before: since 0.19 it had none, because the installed AMS Hand Over Mac was 0.19 and all its lines showed in amber. Now: the picture was retaken with AMS Hand Over Mac 0.21.1 (24) installed, in a test copy with invented data: the bar after typing "hand over" (1280 × 512 px), with the six Hand Over lines of 4.12e "AMS Hand Over Mac lines" (0.18), none in amber. The part has 4 lines (3 before); the new first line is "Type hand over or capture for its six lines; ↩ starts a capture or opens the app." Verified: `amslaunch://closekey` closed the Settings window in the test copy (0.19 behaviour through the standard menu, window had the keyboard) and in the installed 0.19.1 (through the app's own key monitor).

### 4.42 Settings keys and ⌘, to the line's page (0.20)
Before (0.19.2): Esc did nothing in Settings (only ⌘W, 4.41, or the red window button closed it); there was no key for the snippet search; ⌘, in the bar (4.26) always opened Settings on the page it showed last; the keys were written nowhere in Settings. Now:
- Esc closes the Settings window. It is handled in the app's own key monitor `AppDelegate.closeKey` (the one that takes ⌘W): only when the event's window is the Settings window, it has no sheet on top, and `AppDelegate.recordingKey` is false. While a key is being recorded Esc still cancels the recording; with an edit sheet open Esc is Cancel, as before. The Speed window does not close on Esc (⌘W still closes it).
- ⌘F (key code F, ⌘ alone), also in `closeKey`: anywhere in the Settings window it opens the Snippets page (if another page shows) and posts the notification "focusSearch"; that page puts the cursor in its field "Search all snippets".
- ⌘, in the bar opens the page for the chosen line. Rule `SettingsJump.page(forLineID:)` in `Core/Sources/LaunchCore/Extras.swift`: a line id starting `snippet:` gives the Snippets page, `link:` gives Links, `search:` or `searchhint:` gives Web searches, anything else gives nil (apps, commands, answers, files: the page shown last, as in 4.26). `AppDelegate.openSettings(page:group:)` opens the window on that page; for a snippet it also passes the snippet's group, and the notification "showGroup" makes the Snippets page choose that group in its group list. The small gear "⌘, Settings" (`barSettings`) in the key strip calls the same callback and does the same. The menu's "Settings…" (⌘,) is unchanged (page shown last). Rule test in `Core/Tests/LaunchCoreTests/RulesTests.swift`.
- Keys line: at the top of every Settings page a small grey line with a keyboard symbol: "Esc or ⌘W: close  ·  ⌘F: search snippets  ·  ⌘, in the bar: the chosen line's page" (identifier `keysLine`) (changed in 0.23, see 4.46).
- The grey line under the version (identifier `closeHint`; since 0.23 `keysLine`) now reads "Esc or ⌘W: close this window" (was "⌘W: close this window") (changed in 0.23, see 4.46).
- Check links: unchanged; `amslaunch://key/settings` now also follows the chosen line (section 12).
- Guide: How it works part "The bar" says ⌘, opens the page that fits the chosen line and has one new line about Esc, ⌘W and ⌘F in Settings; Signs in this app has the new signs Esc and ⌘F (section 14).

### 4.23 ⌘1–⌘9 back (0.12)
Since 0.12 ⌘1–⌘9 run the 1st–9th line of `state.lines` (the order seen on screen, also in Coloured groups) as ↩ does; ignored when fewer lines. Rows 1–9 show "⌘n" (the chosen row shows "↩ verb"; Slim list: "kind · ⌘n"). Rows from the 10th have none. Ranking (4.22) is unchanged. Table row "⌘1 … ⌘9 | the action of that line, as ↩ does" is valid again.

### 4.22 No ⌘ numbers (0.8.1) — replaced by 4.23 in 0.12
⌘1–⌘9 and the ⌘ numbers beside lines are removed. Order comes from `Ranking.worth`: match quality + up to 40 for how often a line was picked (7·log2(1+count)) + 10 if picked in the last 7 days (0.12; before: 20 / 4· / 5); with nothing typed, the picked lines by count then last use. Picks are recorded when a line is run.

### 4.43 Screenshot history (0.21)
- Words: `history`, `screenshots`, `screenshot history`, or `his…` (any start of "history" from 3 letters: `his`, `hist`, `histo` …) list the newest captures of AMS Hand Over Mac. Merge rule like the "received" lines (4.29): typed in full (`history`, `screenshots`, `screenshot history`) the lines rank first; a shorter start such as `his` puts them after lines that fit better.
- Source: the folder `~/Pictures/Hand Over history` (the "Pictures › Hand Over history" in the detail). The newest 40 files, newest first. The folder is read at most every 5 seconds (cached in between), so typing does not hit the disk on every key.
- Line: a small thumbnail of the screenshot as its picture, title "Screenshot", grey detail "Today 07:12 · Pictures › Hand Over history" (also "Yesterday 09:10 · …", "6 Dec 14:05 · …"). The preview pane beside the list shows the picture.
- Keys: ↩ copies the picture to the clipboard and the bar closes (paste with ⌘V). ⌘↩ opens it in AMS Hand Over Mac with its marks still changeable, through the link `amshandover://history/<file name>` (the file name only, percent-encoded). ⌘Y looks at it big (Quick Look, as on file lines). ⌃↩ sends it to the iPhone (as 4.28). ⌥↩ copies its path.
- Nothing there (folder missing or empty): one grey line "No screenshots yet — AMS Hand Over Mac 0.24 keeps them in Pictures › Hand Over history".
- Needs AMS Hand Over Mac 0.24 or newer: that version copies each capture into the history folder at once and keeps the folder. An older Hand Over only gives the empty line.
- Guide: How it works has the part "Screenshot history" (no picture yet; the picture is still to be taken); Signs in this app has the new sign "small picture of a screenshot on a line" (section 14).
- Not in the demo copy.

### 4.44 Snippet list shows every row (0.21, fix)
Before (0.20): Settings › Snippets did not show the first row of its list, because the List view never drew its first row. A group that said 2 showed only 1 (My snippets showed "AMS Financial Steward" only; the hidden row was "Screenshot"); searching "scre" showed 2 of 3 matches and "scree" (only match: Screenshot) looked empty. Now: every row shows, and the list scrolls to the top whenever the chosen group or the search words change.

### 4.45 Find a screenshot by its text (0.22)
- Words: `hist`, then a space, then one or more words, for example `hist mail` or `hist invoice 2026`. The start word is `history`, `screenshots`, `screenshot` or any start of `history` from 4 letters (`hist`, `histo` …). `his mail` does not search screenshots. Before (0.21): `hist` only listed the newest 40 (4.43); the words after it found nothing.
- Match: the bar lists only the screenshots whose text contains ALL typed words. Capital letters and accents do not matter; a word fits anywhere inside a longer word ("mail" finds "Mailbox" and "email"). Core code: `ShotAsk.search` (splits the typed text into start word and words), `ShotAsk.fits` (the all-words test), `ShotAsk.excerpt` (about 60 characters around the first hit).
- Reading the pictures: `ShotText` (App/Sources/HandOverTies.swift) reads the text of each picture with the Mac's own text recognition (Vision), in English, Swedish and German. On this Mac only; nothing is sent anywhere.
- Memory: each picture is read once (roughly a third of a second each). The text is kept in `shot-text.json` in `~/Library/Application Support/AMS Launch Mate`. A picture whose marks changed (its file changed) is read again; a picture that left the folder is forgotten.
- Timing: the reading starts as soon as `hist` is typed (the plain list of 4.43), so it is usually done when a word is typed. While pictures are still being read, one grey line at the end says "Reading the screenshots… 12 of 40" and the list fills in by itself.
- Found line: the small picture, title "Screenshot", grey detail = the time and then the words around the hit, for example "Today 07:12 · …your order from Mailbox has shipped…" (about 60 characters of the text). Found lines come first in the bar, newest first.
- Keys: as on every screenshot line (4.43): ↩ copies the picture, ⌘↩ opens it in Hand Over with its marks changeable, ⌘Y looks at it big, ⌃↩ to iPhone, ⌥↩ copies the path.
- Nothing found: one grey line, No screenshot with "mail" in it (the typed words in the quotes).
- Works with AMS Hand Over Mac 0.24 as installed; Hand Over itself was not changed.
- Guide: the part "Screenshot history" has one new line ("Add a word, such as hist mail, to find screenshots by the text in them."), 7 lines now, 6 before. No new sign.
- Test: `testShotSearch` (one data test). Nothing in 0.22 was tried by hand yet.
- Not in the demo copy.

### 4.47 Spoken confirmation + search on Links and Web searches (0.24)
- New field `say` (String, empty = silent) on Snippet, Link, WebSearch, OwnKey; old files read as "". Rule `Spoken.words(_:isOn:)` trims, caps at 120 characters, nil when empty or switched off (test SpokenTests).
- `Speaker` (App/Sources/Speaker.swift): AVSpeechSynthesizer, system voice; a new phrase cuts off one still speaking. Switch `speakWhenDone` (UserDefaults, default on) in Settings › The bar, id `speakWhenDone`.
- When: snippet after it was typed OK (keyword or bar); link on open (bar, key); web search when its line opens (`search:<id>:<words>`); own key when it runs. Key of kind link: key words if any, else the link's.
- Editors: box "Say when done (empty = silent)", ids snippetSay, linkSay, searchSay, keySay.
- Links page: field "Search links" (findLinks), Web searches page "Search web searches" (findSearches); match on name, short word, address/target, say.
- Older apps on another Mac do not know `say` and drop it when they save that record.

### 4.46 A calmer Snippets page (0.23)
- Right panel colour at night (0.23): every Settings page stands on a grey of 17 % white (before: the window's own black, about 12 %), so the panel does not merge with a dark app behind the window. By day it is unchanged. Identifier `settingsPanel`.
Before (0.22): Settings › Snippets was very busy. The top row had the title and three buttons (Off in apps…, Edit group, New snippet), under it a block of 3 small lines (the grey Alfred note, the Backspace switch), and above every Settings page the keys line (4.42). "Search all snippets" stood in a field with a yellow frame. Each group in the list showed its name, a number and a yellow on/off switch (6 switches for 6 groups). Now:
1. Top row: the title "Snippets", one button "Options" and the main button "New snippet". Nothing else in that row.
2. Options (new button, small panel): holds "Off in apps…" (6.5), the switch "Backspace right after a snippet brings the keyword back" (key `undoExpansion`, on to begin with, 4.40) and the grey Alfred note. The red Alfred warning ("Alfred is expanding snippets too — words vanish…", 6.9) stays on the page itself when it applies, because it is a real problem.
3. Search: "Search all snippets" stands right under the title, in a quiet grey outline; no yellow frame. ⌘F (4.42) still puts the cursor in it.
4. Groups list: name and number only, no switches (0 now, 6 before). A group that is switched off is grey and shows "off" instead of its number. Switching a group on or off moved into Edit group: the group's own page has a switch "On" (same stored value as before).
5. Group heading: the list on the right starts with the group's name and, at its right, "Edit group" (before: a button in the top row). While searching, the heading says "Results".
6. Keys line: it no longer stands at the top of every Settings page. It stands at the bottom left under the version number, short: "Esc close · ⌘F search" (identifier `keysLine`, now on this line; the old `closeHint` identifier is gone); it replaces "Esc or ⌘W: close this window" (4.41, 4.42). The top-of-page line is gone. ⌘W still closes the window; the ⌘, rule (4.26, 4.42) stays in How it works only.
Unchanged: the bar, the keys, the data and the file format. Guide: How it works part "Snippets" says where the group switch and the Backspace switch are and has one new line about Options (7 lines, 6 before); part "Bring over from Alfred" says to switch On in Edit group; part "The bar" mentions the small line under the version. Signs in this app has one new sign, the grey word "off" on a group (section 14); the ⌘W sign names the new line.

## 5. Answers: sums, units, currency, time zones (`Calc.swift`)

The text must be at most 100 characters and 30 words. Tried in this order: time zone, conversion, sum. The first that fits shows as the answer line; if none fits, no answer line.

**Sums.** Numbers with a decimal point or comma (the mixed form "1,234.50" or "1.234,50" is read by which sign comes last), and spaces between thousands ("1 000 + 2 500"). Operators `+ - * / × ÷ ^`, brackets, unary minus, `%` and `of`. Usual order: ^ before × ÷ before + −; ^ is right to left (`2^3^2` = 512). Percent: "15% of 240" = 36; "240 + 15%" = 276 (percent of the left side); "240 − 15%" likewise; "5%" alone is no sum. At least one operation is needed, so a lone number is no answer. Division by zero, results of 10^15 or more, and more than 120 pieces give no answer. The result has at most 6 decimals, no trailing zeros, with the Mac's decimal sign and no thousands signs.

**Units** ("5 km in mi", "5 km to mi"): length (mm cm m km in ft yd mi), weight (g kg lb oz), volume (ml cl dl l cup tbsp tsp gal fl oz), speed (km/h mph m/s knot), area (m² km² ha acre), time (s min h d week), temperature (c f k, "°" allowed). Long names and plurals work (inches, feet, kilometres, pounds, hours …). Different families (kg in km) give nothing. Result: 2 decimals (4 when below 1) without trailing zeros, with the unit's symbol.

**Currency** ("100 usd in sek", "$50 in eur", "200 kr in eur"): three-letter codes in any case, and the signs $ € £, "kr" (SEK), and the words dollar(s), euro(s), krona, kronor. Needs a rate for both currencies; without one, nothing shows. Result: 2 decimals, thousands separated by spaces, plus the currency code; the grey words say "100 USD in SEK". Rates: see below.

**Time zones** ("3pm in Tokyo", "15:30 London in New York", "time in Sydney", "now in Tokyo"). The clock is "15:30", "15.30", "3pm", "3 pm", "3:30pm". Without a source city, the Mac's own time zone is the source. Result "HH:mm City", plus a weekday in brackets ("(Wed)") when the day there differs from the day here. Cities known (and some other names): Tokyo, New York (nyc), London, Paris, Berlin, Stockholm, Norrköping, Oslo, Copenhagen, Helsinki, Madrid, Málaga, Rome, Lisbon, Amsterdam, Vienna, Zurich, Athens, Istanbul, Moscow, Reykjavik, Dubai, Mumbai (delhi, india), Bangkok, Singapore, Hong Kong, Shanghai (beijing), Seoul, Sydney, Melbourne, Auckland, Los Angeles (la), San Francisco (sf), Chicago, Denver, Toronto, Vancouver, Mexico City, São Paulo, Buenos Aires, Cairo, Johannesburg, Nairobi, Honolulu, and UTC, GMT, CET, EST, PST.

**Rates.** The European Central Bank's public daily file (`https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml`), fetched once when the app starts, only if the saved file `rates.json` is older than 12 hours; the request carries only a plain client name, nothing about the owner. A fetch is kept only if it holds more than 5 currencies. Euro is added at 1. Until a first fetch has worked, currency answers do not show (units and times do).

## 6. Snippets

### 6.1 What a snippet is

Name, keyword (may be empty), text, group, "Expands while typing" (default on). A group has a name, a colour (one of violet, magenta, blue, orange, green, red, amber, indigo, pink, brown; the next new group gets the first colour not yet used), a prefix and a suffix typed before and after every keyword of the group, and an on/off switch (changed in 0.23, see 4.46: set in Edit group, not in the list).

What is typed = group prefix + keyword + group suffix (a snippet without keyword has none). Example: group sign ";" and keyword "reg" → `;reg`.

A snippet is found in the bar when it is not removed and its group is not removed — also when its group is switched off, and also when it has no keyword or does not expand while typing. The bar finds it by its name and by what is typed for it.

### 6.2 When a keyword counts

- The key watcher looks at every typed character in every app, except when: the bar is open; the fill-in window is open; one of Launch Mate's own windows is in front; the app in front is on the "Off in apps" list; the keys are not allowed.
- Only snippets that expand while typing, in groups that are switched on, count.
- The text just typed ends with what is typed for a snippet → it fires at once, with no ending key. Longer ones are tried first (`addr2` before `addr`). The last 21 characters at most are remembered (the longest keyword + 1).
- Start-of-word rule: when what is typed starts with a letter or a digit, it counts only at the start of a word (the character before it is no letter or digit). Keywords that start with a sign (`;reg`, `!!cmd`, `::x`) fire anywhere.
- Backspace takes the last character from what is remembered. A click, an arrow key, Esc, Home, End, Page Up/Down, forward-delete, any key held with ⌘ or ⌃, and a switch to another app make it forget what was typed.
- What Launch Mate types itself is marked and never read as typing by the owner.
- Two snippets cannot share what is typed: the editor refuses to save and says which snippet has it ("… is already used by …").

### 6.3 Typing it

The keyword is erased with as many Delete presses as it has characters, then the text is typed, then (for `{cursor}`) the cursor steps left. The clipboard is never touched.

- Typing plan: the text is cut in pieces of at most 20 UTF-16 letters (the Mac's limit per typed event); a line break is a key of its own, ⇧↩, so a chat app makes a new line instead of sending. Short pauses between pieces keep the order in slow apps.
- Fill-in: see 6.4.
- A snippet picked in the bar is typed 0.15 s after the bar closes, with nothing erased.

### 6.4 Placeholders

| Written | Becomes |
|---|---|
| `{date}` | the date (medium form, in the Mac's language and region) |
| `{time}` | the time (short form) |
| `{datetime}` | date (medium) and time (short) |
| `{date +1d}` `{time -30m}` | shifted; units `y` year, `M` month, `w` week, `d` day, `h` hour, `m` minute, `s` second; several allowed (`{date +1M -2d}`) |
| `{date:long}` | forms `short`, `medium`, `long`, `full` |
| `{date:yyyy-MM-dd}` | any other form text is a date pattern |
| `{date -1d:long}` | shift, then form |
| `{clipboard}` | the clipboard's text, read only when a snippet asks |
| `{cursor}` | nothing; the cursor ends up here (the first one counts) |
| `{ask:Name}` | the answer to the question "Name" |

Anything not understood (for example `{date +1x}`) is left as written. The same question asked twice is asked once. With `{ask:…}`: the keyword is erased first, a small window ("fill-in") shows the snippet's name and a box per question, then "Cancel" (Esc) or "Type it" (↩). Cancel, or clicking away, types nothing. Typed answers are then put in.

The snippet editor has five buttons that add a placeholder: Date, Time, Clipboard, Cursor, Ask for…; and says "Asks for: …" under the text. ⌘↩ saves; Esc cancels.

### 6.5 Off in apps

Snippets › "Off in apps…": a list of apps where no keyword expands (stored by the app's bundle name). "Add app…" picks from the apps on the Mac; "Remove" takes an app off the list (this list is a setting, not one of the owner's things).

### 6.6 Editing

- Snippets page: a column of groups (colour dot, name, number of snippets, On switch) (changed in 0.23, see 4.46: no switch in the list; it moved into Edit group), the snippets of the chosen group (name, keyword capsule or "bar only", first line of the text), "Search all snippets" (name, keyword or text, across groups; a dot shows the group). Buttons: Off in apps…, Edit group, New snippet (changed in 0.23, see 4.46: Options, New snippet; Edit group beside the list heading); "New group" under the groups.
- Snippet without a name: the first line of its text (40 letters), else "Untitled". Group without a name: "New group".
- "Remove" hides; see 10.

### 6.7 The snippet picker on its own key (0.2)

- Default key ⌥⌘P (like Alfred's). It opens the bar in "Snippets only": the heading "Snippets only" shows above the lines, and only snippets are found (also those without a keyword and those whose group is switched off, as in 6.1).
- Nothing typed: the snippets most picked first, then most recent, then name; at most 9. Typing filters them with the usual ranking (4.4), snippets only.
- ↩ types the snippet where the cursor was (0.15 s after the bar closes, nothing erased, as in 6.3); ⌘↩ copies it. The same key again, or Esc, closes the bar.
- Settings › The bar has the line "Snippet picker key": the key shown as symbols, "Change…" (then the next key combination with at least ⌘, ⌥ or ⌃ is taken; Esc cancels) and "Off". Kept in the app's own settings.
- If another app already uses the key (Alfred, for example), the Mac refuses it. The page then says in amber "ⓘ This key is used by another app. The picker does nothing until you change it or free the key." and the key does nothing. Looked at again when the page opens and after every change.
- Needs no extra permission.

### 6.8 New snippet from marked text (0.2)

- Where: the menu bar menu item "New snippet from marked text", and a bar command line (an indigo Command line with the text.badge.plus symbol) with the same name; also found by "marked", "selection", "new snippet".
- What it does: reads the text marked in the app in front. First through Accessibility (`kAXSelectedTextAttribute` of the focused element). If that app does not tell, a short copy is used: ⌘C is sent, the clipboard is read after up to 0.4 s, and the clipboard is put back as it was (text, and other kinds of content, restored). If nothing is marked: a grey note "Nothing is marked" in the bar or a short beep from the menu, and nothing opens.
- Then the snippet editor opens with the text filled in; the name is empty and the keyword is empty; the owner gives a name and a keyword and presses Save (⌘↩) or Cancel (Esc). Nothing is saved before Save. The group is the first group that is on.
- The text read is never kept or sent anywhere.
- A link for other apps: `amslaunch://new-snippet?text=…` (text made safe for an address) opens the editor with that text filled in, without reading the marked text. For PopClip or AMS Text Mate.

### 6.9 Alfred warning (0.2)

- Alfred expands snippets too when its "Automatically expand snippets by keyword" is ticked. Then both apps type, and words vanish.
- How Launch Mate notices: right after it has typed a snippet, it counts Delete presses it did not make itself. More than 2 within 0.8 s means another app took letters away.
- Then a red line shows, three places: at the top of the Snippets page, in the menu bar menu, and in the bar (above the lines): "Alfred is expanding snippets too — words vanish. Untick Alfred › Features › Snippets › Automatically expand snippets by keyword." A button "I fixed it" next to it takes the line away (it comes back only if it is noticed again). The state is kept in the app's own settings.
- Also while Alfred is running, the Snippets page shows a small grey reminder: "Alfred is running. Its setting Automatically expand snippets by keyword should be unticked, or both apps type." It goes when Alfred is not running, and is not shown while the red line shows.

## 7. Links and short names

- A **link**: name, short name (may be empty), target. Kind from the target: starts with `/` or `~` → folder or file; starts with `http://` or `https://` → web page; anything else → page inside an app (for example `amspara://capture`). "Choose a folder or file…" fills in the path; "Try it" opens the target before saving. A link without name gets its target as name.
- A **short name for an app**: choose an app on the Mac and type a few letters. Typing them puts that app first (worth 200). If an app has two short names, the first counts. Short names are not checked for duplicates.
- A link's short name works the same way.
- Apps are found in `/System/Applications` (and Utilities), `/Applications` (and Utilities), `~/Applications`, `/System/Library/CoreServices/Applications`, one folder level down, and Finder.

### 7.1 Keys of their own (0.4)

Settings › Keys, second block "Your keys". A key of its own opens one thing from anywhere on the Mac.

- **The list**: each row shows the key cap ("Hyper C", "⌃⌥K", "⌥⌘F5"; "No key" while none is chosen), the thing's name, and its kind in grey: App, Link, Folder or file, Web address, Apple Shortcut. Button "New key" (full colour). A click on a row edits it.
- **The editor** is a sheet with Cancel and Save (Esc is Cancel). Step one, "What it opens", five kinds:

| Kind | Target held | How it is chosen |
|---|---|---|
| App (`app`) | the app's place | from the list of apps on the Mac |
| Link (`link`) | the id of one of the owner's links | from his links; the row shows the link's own name, so a renamed link shows its new name |
| Folder or file (`place`) | the path | "Choose…" opens the Mac's file window |
| Web address (`web`) | the address | typed; also pages inside apps such as `amspara://capture` |
| Apple Shortcut (`shortcut`) | the Shortcut's name | from the Mac's Shortcuts (4.16) |

- Step two, under "Its key", "Record key…" (beside it "Try it" opens the thing at once, without saving): hold ⌘, ⌃ or ⌥ (or Caps Lock when Hyper is on, 7.2) and press a key. A key needs ⌘, ⌃ or ⌥; a key with none of them is not taken. The cap shows the key's own letter, or a word for keys without one (Space, Return, Tab, Esc, arrows, F1 to F20).
- **Refused** with a red line when the same key is already used inside Launch Mate by another key of its own, or by the snippet picker: "Safari has this key already" (the name of the thing, or "The snippet picker").
- **Amber triangle** on a row: "Another app uses this key already" (the Mac refused the key because another app took it first), or "Its link was removed" (a link key whose link was removed; the key opens nothing and is left off the card).
- **Pressing the key**: an app opens, or comes to the front when it runs; a link or web address opens in the default way; a folder or file opens in Finder; a Shortcut runs.
- **Remove** puts the key on the Removed page, where "Bring back" returns it. Nothing is deleted; Remove sets `removedAt`.
- The keys are in the shared iCloud file (11.1, file format 3) and join Macs thing by thing like the rest.
- Needs Accessibility only for Hyper (7.2); other keys use the Mac's own hot-key list.

### 7.1b Settings window position (0.8.3)

Every time the Settings window is opened it is fitted to the visible area of the screen the pointer is on: smaller if larger than the screen, moved in if an edge is outside, centred if it was on another screen. (`AppDelegate.fitOnScreen`)

### 7.2 The Hyper key on Caps Lock (0.4)

Settings › Keys, first block "Hyper key".

- Three switches: "Caps Lock is the Hyper key" (starts **off**; the owner switches it on himself), "A short tap is Escape" (on) and "Holding it for a second shows the card of your keys" (on). The last two work only while the first is on.
- **No latched capitals (0.8.1)**: each time the Caps Lock remapping changes (switch on, switch off, app quits) the Mac's "capital letters on" state is cleared (IOHIDSetModifierLockState), because a latched Caps Lock cannot be undone by a key that now sends F18.
- **Button "Fix stuck capitals" (0.8.2)**: under the Hyper switch, full colour. A click clears the Mac's "capital letters on" state at once and shows "Done: letters are small again." for 3 seconds. Works whether Hyper is on or off. Identifier `fixCaps`.
- **Hyper** is ⌃⌥⇧⌘ held together. While Caps Lock is held, any other key pressed counts as Hyper plus that key, so "Hyper C" is a key like any other.
- **A short tap** on Caps Lock alone, let go within 0.3 s, sends Escape (when its switch is on).
- **Holding it alone** for 1 second shows the card of keys (7.3). A press of another key during that time makes it a Hyper press and no card shows.
- While Hyper is on, Caps Lock no longer writes capital letters. Switching it off, or quitting the app, gives Caps Lock back.
- **How**: the Mac's own key remapping (`hidutil property --set`, Caps Lock → F18) and a key watcher that sees F18 go down and up and adds ⌃⌥⇧⌘ to the keys pressed in between. The watcher needs the Accessibility permission, "Type for you" (3), which was given already. The remapping is set again at every start of the app, because a restart of the Mac forgets it. Other remappings found by `hidutil property --get UserKeyMapping` are kept as they are.
- **Another tool first**: when Caps Lock is already changed into something other than F18, Launch Mate leaves it alone and says in amber: "Another tool has changed Caps Lock already. Launch Mate leaves it alone."
- Works on the built-in keyboard and on any plugged-in keyboard, only while the app runs.
- The snippet picker's key (6.7) is shown as "Hyper P" when it uses all four modifier keys.

### 7.3 The card of your keys (0.4)

- A small floating window listing every working key and what it opens: the key cap on the left, the thing's name, its kind in grey. Hyper keys come first, then the others by the key's cap. Keys with no key chosen, removed keys and keys whose link was removed are left out.
- It shows while Caps Lock is held alone for 1 second, and goes when it is let go or another key is pressed.
- Also: the Command line "Card of your keys" in the bar, and the button "Show the card" on the Keys page. Opened this way, Esc or a click closes it.

## 8. Mac commands

| Line | Does | Asks first |
|---|---|---|
| Sleep | puts the Mac to sleep (`pmset sleepnow`) | no |
| Lock the Mac | sends ⌃⌘Q (the Mac's Lock Screen key); needs Accessibility | no |
| Empty the Bin | asks Finder to empty the Bin (the Mac asks once for the right to control Finder) | yes: "Everything in the Bin is deleted for good. This cannot be undone." |
| Quit all apps | asks every open app with a Dock icon to quit, except Launch Mate and Finder; apps with unsaved work ask themselves | yes |
| Launch Mate settings | opens the settings window | no |
| Switch day and night look (0.2) | switches the whole Mac between light and dark (4.11) | no |
| Internet speed test (0.2) | runs `networkQuality` (4.13) | no |
| New snippet from marked text (0.2) | opens the snippet editor with the marked text (6.8) | no |
| Card of your keys (0.4) | shows the card (7.3) | no |
| Restart the Mac (0.19) | restarts; the Mac's own dialog with a countdown (4.36) | the Mac asks |
| Shut down the Mac (0.19) | shuts down; the Mac's own dialog with a countdown | the Mac asks |
| Log out (0.19) | logs out; the Mac's own dialog | the Mac asks |
| Eject all disks (0.19) | ejects external disks and disk images (4.36) | no |
| Mute / Unmute (0.19) | one line that follows the sound's state | no |
| Quit <app> (0.19) | quits one open app; ⌘↩ force quits (4.35) | ⌘↩ only: "Force quit Safari?" |
| Add to PARAGON: … (0.19) | sends the words to PARAGON's inbox (4.34) | no |
| Connect / Disconnect <device> (0.19) | Bluetooth (4.37) | no |

CleanShot X lines (4.9), System Settings pages (4.10), battery lines (4.12) and Apple Shortcuts (4.16) are described in section 4.

## 9. Bring over from Alfred

Settings › Bring over from Alfred. Copies; Alfred is never changed.

- Where: Alfred's sync folder if set (read from Alfred's own preferences), else `~/Library/Application Support/Alfred/Alfred.alfredpreferences`. If neither exists: "Alfred's settings were not found on this Mac."
- **Snippets**: each folder in `snippets` becomes a group (name = folder name, id `alfred-group-<name>`, prefix and suffix from Alfred's folder settings, the next unused colour); each snippet file becomes a snippet (id `alfred-<uid>`, name, keyword, text; "do not auto expand" becomes "Expands while typing" off). `{clipboard:3}` becomes `{clipboard}`; other text is copied as written. "Emoji Pack" is skipped when "Also the emoji pack" is switched off (on by default).
- **Workflows**: only simple ones become links: a keyword input that takes no argument, joined directly to "open a URL" (not when the address holds `{query}` or `{var:`) or "open file or folder" (one link per path; id `alfred-link-<folder>-<uid>`). All other workflows are skipped; their names are collected but not shown in 0.1.
- **Merging**: only what is not already here by id is added, so a second run adds only what is new, never overwrites what was edited, and never brings back what was removed.
- The page first says "Would add n snippets in n groups and n links." (or "Everything is already here."), and after the run "Added …".
- Before anything is added, the file as it was is written to `Safety copies/before-bringing-over-YYYY-MM-DD-HHMMSS.json`. If that cannot be written: red "Could not write the safety copy. Nothing was changed." These "before" copies are never cleared by the 30-day rule.

**Groups that start switched off.** A brought-over group with nothing to type first (no prefix) that holds at least one snippet which expands while typing and whose keyword starts with a letter or digit starts switched off (`AlfredImport.startsOff`). Reason: Alfred only expands by itself when that is switched on there, and plain-letter keywords would fire at the start of ordinary words. The snippets are still found in the bar. To use the group while typing: Edit group, add a sign to type first, switch it on (changed in 0.23, see 4.46: the switch is "On" inside Edit group). The Alfred page says so.

## 10. Settings pages

Window about 860 × 580 pt (at least 820 × 540), sidebar 200 pt, the version "Version 0.5 (9)" under it (identifier `versionLine`) and, from 0.19.1, a second small grey line "Esc or ⌘W: close this window" (changed in 0.23, see 4.46) (`closeHint`, 4.41, 4.42; "⌘W: close this window" in 0.19.1). Pages, each with its own colour: Snippets (magenta), Links (orange), Web searches (0.2, coral — a warm red-orange, never the signal red), Short names (violet), Keys (0.4, sky, symbol `keyboard`, `Palette.keys`), The bar (blue), Bring over from Alfred (indigo), iCloud (0.3, symbol `icloud`, colour `Palette.cloud`), Permissions (green), Removed (brown), How it works (amber), What's new (pink). Web searches stands after Links. Keys stands between Short names and The bar; its content is in 7.1 to 7.3. iCloud stands after The bar and before Bring over from Alfred; its content is in 11.1.

- Sheets all have Cancel and Save (Done on lists); ⌘↩ saves a snippet; Esc cancels.
- **Removed** (0.19) has a new top section "Hidden from the bar" (4.32): lines hidden with ⌃⌫, each with its kind, name and "Bring back"; stored in `hidden.json`.
- **The bar** (0.19) also has the switch "Show the CleanShot X lines" (4.9). **Snippets** (0.19) has the switch "Backspace right after a snippet brings the keyword back" (4.40) (changed in 0.23, see 4.46: inside Options).
- **Removed**: groups, snippets, links and short names that were removed, newest first, each with "Bring back". Nothing is deleted: Remove sets a "removed" date. A removed group hides its snippets (they are not marked; bringing the group back returns them).
- **The bar**: three looks as buttons, a line about the two taps and Esc, the switch Open at login, and (0.2) the Snippet picker key (6.7) with "Change…", "Off" and the amber line when the key is taken.
- **Web searches** (0.2): the list of searches (name, short word as a grey capsule, the address). Buttons: New search; click a line to edit it. The editor has Name, Short word, Address (with a note "Put {query} where the words go"; the editor refuses an address without `{query}` or without `http://` or `https://`), "Try it" (opens the address with the word "test"), Remove, Cancel and Save (⌘↩ saves; Esc cancels). "Remove" hides the search and it goes to Removed, where "Bring back" returns it; nothing is deleted. (The five ready-made ones can be edited and removed like the others; a removed one comes back through Removed.)
- **Keys** (0.4): see 7.1 (Your keys), 7.2 (Hyper key) and 7.3 (the card, with the button "Show the card").
- **Removed** (0.4) also holds removed keys of their own, each with "Bring back".
- **Removed** (0.3): a thing removed on the other Mac also appears here once it has joined in (11.1).
- **Removed** (0.2) also holds removed web searches, each with "Bring back". A bring-back that would give two searches the same short word is refused with a line naming the other one.
- Red line on top: "Could not save your things. Nothing is lost while the app stays open." (the next change tries again; also tried every 2 seconds while the app waits for the Mac's permission). Amber line on top: the file could not be read and a safety copy is in use.

The menu bar menu: Open the bar (tip "Or tap ⌘ twice"), Pick a snippet (0.2, tip with its own key), New snippet…, How it works, "Version 0.1 (1)", Settings… (⌘,), Quit AMS Launch Mate (⌘Q); above them, when needed, a red "Could not save your things", an amber "Allow keys and typing…" and (0.2) the red Alfred line (6.9). (0.2) "New snippet from marked text" stands under "New snippet…", and the version reads "Version 0.5 (9)". The bar, not the menu, has the line "Card of your keys".

## 11. Data

Folder: `~/Library/Application Support/AMS Launch Mate` (never in the repository).

| File | Holds |
|---|---|
| `launch-mate.json` | everything the owner made |
| `launch-mate-safety-copy.json` | the file as it was before the last change |
| `Safety copies/launch-mate-YYYY-MM-DD.json` | the file as it was before that day's first change; the newest 30 are kept, older ones removed |
| `Safety copies/before-bringing-over-….json` | before a bring-over from Alfred; never removed automatically |
| `unreadable-<seconds>.json` | a file that could not be read, put aside, never overwritten |
| `picks.json` | how often and when each line was picked (kept apart: losing it harms nothing) |
| `rates.json` | the last currency rates fetched |
| `timers.json` (0.19) | running timers, so they survive a quit (4.33) |
| `hidden.json` (0.19) | lines hidden from the bar with ⌃⌫ (4.32); this Mac only |
| `speed.json` (0.2) | the last internet speed test: time, download, upload, responsiveness |
| `~/Documents/03 Home/02 IT/01 SW/AMS Launch Mate/launch-mate.json` (0.3) | the shared file in iCloud, see 11.1 (not in this folder) |

**File format 1**: `format`, `groups` (id, name, colour, prefix, suffix, isOn, removedAt), `snippets` (id, groupID, name, keyword, text, auto, removedAt), `links` (id, name, keyword, target, removedAt), `shortNames` (id, short, appPath, removedAt), `offApps` (bundle names), and (0.2) `searches` (id, name, short, address, removedAt). The format number stays 1: a file from 0.1 has no `searches`, and gets the five ready-made ones (4.8) when it is read; they are saved with the next change. A 0.1 copy of the app reading a 0.2 file ignores `searches`. Dates as text with thousandths of a second (`2026-12-02T07:53:10.123Z`); whole-second dates are read too. A missing value gets its default; a value of the wrong kind is an error, so a damaged file is noticed and never read as empty.

**File format 2 (0.3).** The shared file and this Mac's own file use format 2: the same lists as format 1 (groups, snippets, links, shortNames, offApps, searches), and every thing (group, snippet, link, short name, search) carries `changedAt`, the time of its last change (dated text as above). A file in format 1 is still read; a thing without `changedAt` counts as the oldest possible time (it loses against any dated one). A file from a newer format is never written by an older version.

**Loading**: the file; if it cannot be read or has no groups, it is put aside and the safety copy is tried, then the dated copies, newest first; if none is good, a first start (one empty group "My snippets", magenta). An amber line says which copy is in use.

**Saving**: a good file is first copied to the safety copy and, once a day, to the dated copy; then the new file is written in one piece. A library with no groups never replaces a good file. Everything the owner changes saves at once. The first start writes the file at once.

**File format 3 (0.4).** The same as format 2, plus a list `keys` (the keys of their own, 7.1): `id`, `kind` (`app`, `link`, `place`, `web` or `shortcut`), `target` (an app's place, a link's id, a path, an address or a Shortcut's name), `name`, `key` (`keyCode` and `modifiers`; missing = no key chosen yet), `letter` (the key's cap as shown), `removedAt` and `changedAt`. A file in format 1 or 2 has no `keys` and is read as having none. The shared file is written in format 3 too; a Mac still on 0.3 leaves a format-3 file alone, as before (a file from a newer format is never written by an older version). `keys` is joined thing by thing by `id`, like the rest (11.1). Not shared: the three Hyper switches, which stay on each Mac.

## 11.1 Your things in iCloud (0.3)

Settings › iCloud (symbol `icloud`, colour `Palette.cloud`).

**What is shared.** Snippets, groups, links, short names, web searches, (0.4) keys of their own and the list of apps where snippets stay off (`offApps`) also live in one file in the owner's Documents folder, which iCloud carries to his other Mac:

`~/Documents/03 Home/02 IT/01 SW/AMS Launch Mate/launch-mate.json`

Each Mac also keeps its own copy in its own folder (section 11, as before) with its own dated safety copies (30 days); the safety copies were not moved to iCloud, each Mac keeps its own in Application Support as before. The app works without iCloud; changes travel when iCloud is back.

**What stays on each Mac.** What was picked in the bar (`picks.json`), the look of the bar, the picker key, the permissions, and the safety copies. Other local things also stay on the Mac: Open at login (the launch agent file), the currency rates and the speed test result, and the notice that Alfred also expands snippets.

**A second Mac.** A second Mac with Launch Mate gets the same things by itself, with no button to press. A change on one Mac shows on the other within moments of iCloud bringing the file. The app watches the shared folder (a file presenter) and joins in at once when the shared file changes or appears; a change made here is written 0.4 s after it. It also looks again by itself: every 5 minutes when all is in step, every 5 seconds while waiting for iCloud to bring the file, every 10 seconds while looking for a first file, every 30 seconds after a failure or when the folder cannot be reached.

**The merge rule.** Things are joined thing by thing, never the file as a whole:
- of two versions of the same thing, the one with the newer `changedAt` wins;
- when the times are equal, both Macs settle it the same way, so both end with the same result (the rule: the record whose canonical text, its fields as JSON with sorted keys, is the greater wins);
- a thing that exists on only one Mac is kept; a change on the other Mac to another snippet is kept;
- nothing is deleted: Remove sets the `removedAt` date, and that is a change like any other, so Remove on one Mac removes on the other too; the thing then waits on the Removed page (10);
- the order follows the shared file.

**Joining iCloud's set-aside copy.** If two Macs write in the same moment, iCloud sets one copy aside. Launch Mate joins that copy in by the same rule. Each set-aside copy is read and joined in, then marked resolved and removed.

**Rules that keep it safe.**
- The app never writes over a shared file it cannot read.
- If iCloud has not brought the file to this Mac yet, the app waits and writes nothing.
- A Mac with nothing of its own never writes an empty file.
- A file with no groups never replaces a good one (as in section 11).
- A file from a newer format is never written by an older version.

**The page.** A status line; the folder with a "Show in Finder" button; a "Sync now" button; and two short lists: "Shared between your Macs" and "Stays on this Mac".

**Status lines (exact words).**

| Sign | Words | Meaning |
|---|---|---|
| green tick | "In step with iCloud", with grey "Last written 10:42" | this Mac and the shared file agree |
| amber clock | "Waiting for iCloud to bring the file to this Mac" | the file is in iCloud but not on this Mac yet |
| amber clock | "Looking for your things in iCloud — this Mac has none of its own yet" | a Mac with nothing of its own is looking for the file |
| amber triangle | "The folder cannot be reached — allow Documents for AMS Launch Mate in System Settings › Privacy & Security › Files and Folders" | the folder cannot be made or reached (the Mac guards Documents); looked at again every 30 seconds |
| amber triangle | "A newer AMS Launch Mate wrote the shared file. Install it on this Mac too; until then this Mac writes nothing to iCloud." | the shared file is in a newer format |
| amber triangle | "Documents is not in iCloud on this Mac — the file is kept here but does not travel" | Documents is not switched on in iCloud |
| red triangle | "The shared file cannot be read. This Mac goes on with its own copy and writes nothing to iCloud." with a button "Use this Mac's copy" | the shared file is unreadable |

**Use this Mac's copy.** Asks first. The unreadable file is kept under Safety copies (its name: `unreadable-shared-<mark>.json`, the mark being a short code of its bytes, so the same file is kept once). Then this Mac's copy is written to the shared file.

**First use.** The first time, the Mac asks once whether AMS Launch Mate may use the Documents folder. The owner says yes. When he says no, the folder cannot be made or reached and the amber triangle "The folder cannot be reached — allow Documents for AMS Launch Mate in System Settings › Privacy & Security › Files and Folders" shows; the app looks again every 30 seconds, and the Mac's own copy keeps working.

## 12. Check links and test mode

`amslaunch://…` (for checks and pictures): `bar?q=text` (opens the bar with that text), `snippets` (0.2: opens the bar in Snippets only), `new-snippet?text=…` (0.2: the snippet editor with that text), `close`, `settings`, `page/<name>` (snippets, links, shortNames, searches, bar, cloud, alfred, permissions, removed, guide, news; 0.3 adds `cloud` for the iCloud page; 0.4 adds `keys`), (0.4) `card` (shows the card of keys), `card/close` (closes it), `lastfiles?q=<start of an app's name>` (opens the bar with that app's last files), `collect?path=<path>` (puts a file in the collection, or takes it out again), `key/<tab|look|collect|back|down|settings>` (what the key does on the chosen line: ⇥, ⌘Y, ⌥↑, Backspace to the apps, one line down; 0.18.1 `settings` = ⌘, in the open bar: closes the bar and opens Settings; 0.20: on the page that fits the chosen line, 4.42), `look/<slim|groups|preview>`, `day`, `night`, `system`, `fillin` (shows the fill-in window of the first fill-in snippet), `windows` (writes the window numbers of the bar, the fill-in window and the settings window to `~/Library/Caches/com.schabbauer.AMSLaunchMate/windows.txt`).

Environment:
- `AMS_LAUNCH_FOLDER=<folder>`: all data in that folder instead of the real one; the app then shows a Dock icon, never watches the keyboard, never uses the keeper, never fetches rates, and the bar stays open when another window is clicked.
- `AMS_LAUNCH_DEMO=1`: invented snippets (Letters: Kind regards `;reg`, Reply: thank you, Today's date, Return address; Signs), links (Reading list `rl`, Weather page, Recipes folder, Capture a task), one short name (`rem`), invented picks, round-number rates, and only Apple's own apps in the list.

- 0.19.2: a key or link whose target is `amshandover://capture/…` (any case) opens with `NSWorkspace.OpenConfiguration.activates = false` (`QuietLink.staysBehind`, `AppDelegate.openLink`), so Hand Over is not brought forward and an open pop-up menu stays on screen for the frozen picture; every other web/app link opens as before. Test: `HandOverTiesTests.testCaptureLinksStayBehind`.
- 0.19.1: `amslaunch://closekey` sends a ⌘W key event through the app to the window that has the keyboard (else to the open Settings window), so a check can see the Settings window close (4.41).
- 0.4, test copy only: `amslaunch://newkey` (the editor for a new key), `amslaunch://hyperkey/hold?code=8` | `hyperkey/tap` | `hyperkey/alone` (the copy presses Caps Lock as F18 itself; start it with `AMS_LAUNCH_HYPERTEST=1` so the Hyper watcher runs without changing the keyboard). `amslaunch://windows` also writes `card=<n>` and `hyper=watching|off`.

## 13. Tests

(0.19) 134 Core tests (before 114). Review fixes add "10/05"→"2", "12/10"→"1.2" and `testTypedLinesCannotBeHidden`. New: `testHandOverVersionCompare`, `testReceivedLinesOrder`, `testWhatCountsAsReceived`; `testWordsInsideSnippetTextFindItBelowNameMatches`, `testBackspaceAfterExpansionUndoesOnlyPlainKeywordExpansions`, `testHiddenLinesAreFilteredAndOnlyMacLinesCanBeHidden`; the week and date, time-zone and translation rules (old answers unchanged); `Commands2Tests` (6: timer words, quit, restart and the like, eject, mute, Bluetooth, PARAGON). Not tried by hand: sending to the iPhone, the received list, translating, Bluetooth, eject, force quit, hiding, the last text, the snippet undo, the kept timers. The amber text is not in the preview pane.

`swift test --package-path Core` runs the data tests of the Core package (0.4 adds 101 rule tests in `KeysTests.swift`: the five kinds of key, the key cap and its words, Hyper recognition (all four modifiers), clashes inside Launch Mate, the card order and what it leaves out, broken link keys, the tap, hold and used-with-another-key timing of the Hyper key, reading and changing the key remapping and leaving another tool alone, reading the Shortcuts list and building a Shortcut line and its edit link, format 3 and the old formats without `keys`, and joining keys between two Macs. 0.3 adds 24 tests: `FilesTests` 7 (what the typed text asks, short places, noise, ranking, walking a folder, the collection, an app's recent-files list), `SharedFileTests` 8 (the shared file's rules: nothing written by an empty Mac, the join of two Macs, newer wins, an unreadable file, no groups, a newer format, a file iCloud has not brought, an empty file) and `SyncTests` 9 (stamping, newer wins both ways, removed beats older live, order, ties, off-apps, merge with itself, holds nothing, an old file still decodes); 0.2 adds: web address and search recognition, `{query}` filling, the ready-made searches added to an old file, battery and `networkQuality` text reading, the more-than-2-deletions rule): answers (Calc), ranking, double tap, keywords, placeholders, typing plan, safety copies and loading (Rules), and Alfred reading and merging. Screens are checked by hand with test mode.

## 14. Signs

| Sign | Means |
|---|---|
| violet / orange / magenta / indigo / blue line or heading | an app / a link / a snippet / a Mac command / an answer |
| grey capsule with letters | what you type: a short name or a snippet keyword |
| ↩ and a verb on the chosen line | what Return does (Open, Type it, Run, Copy) |
| ⌘ ⌘ | two taps on ⌘ |
| ⌘, (0.18.1, 0.20) | opens Settings from the open bar, on the page that fits the chosen line (snippet, link, web search; else the page shown last); the small gear "⌘, Settings" at the right of the key strip does the same |
| ⌘W (0.19.1) | closes the Settings window; the grey line under the version says so |
| Esc (0.20) | closes the Settings window, like ⌘W; while a key is recorded or an edit sheet is open it only cancels that |
| ⌘F (0.20) | in Settings: jumps to "Search all snippets" |
| coloured dot | a snippet group |
| "bar only" | a snippet that is found in the bar but not typed by keyword |
| green tick | allowed, copied, done |
| amber triangle or amber words | needs attention |
| red words | something went wrong |
| rocket taking off in the menu bar (yellow stars, blue window, orange flame) | the app's menu |
| orange line "Open …" or "Search … for …" (0.2) | a web address or a web search; ↩ opens it in the browser |
| indigo line with grey "System Settings page" (0.2) | that page of System Settings |
| blue line with a battery or speed figure (0.2) | a reading, ↩ copies it |
| red line "Alfred is expanding snippets too" (0.2) | another app types snippets too; fix it in Alfred, then "I fixed it" |
| olive line, heading or icon (0.3) | a file or a folder |
| cloud colour, symbol `icloud` (0.3) | the iCloud page |
| green tick "In step with iCloud" (0.3) | this Mac and the shared file agree (the green tick keeps its one meaning: fine, done) |
| amber clock (0.3) | waiting for iCloud (amber keeps its one meaning: needs attention; the clock says what for) |
| red triangle (0.3) | the shared file cannot be read; nothing is written to iCloud |
| green tick, amber triangle, red cross in an octagon in the Speed window (0.16) | a verdict: very good or good / so-so / bad; only there and only for a verdict, the graph lines use magenta, violet, blue, brown and olive |
| capsule with an app's name left of the field (0.3) | that app's last files are shown |
| "2 collected: …" under the field (0.3) | the files in the collection |
| sky colour, symbol `keyboard` (0.4) | the Keys page |
| grey key cap such as "⌃⌥K" (0.4) | the key that opens the thing on that row |
| the word "Hyper" on a cap, as in "Hyper C" (0.4) | Caps Lock held, or ⌃⌥⇧⌘ together, with that key |
| amber triangle on a key's row (0.4) | the key needs attention: another app uses it already, or its link was removed (the same meaning as every amber triangle) |
| red line "… has this key already" (0.4) | the key is used inside Launch Mate already; it is refused |
| indigo line "Apple Shortcut" (0.4) | a Shortcut of the Mac; ↩ runs it |
| amber detail words on a line (0.19) | the line needs something first: "AMS Hand Over Mac is not on this Mac", "Needs AMS Hand Over Mac 0.20 or newer — opens the app instead", "PARAGON is not on this Mac"; same meaning as every amber |
| amber triangle on an answer line (0.19) | the translation language is not downloaded, or the Mac could not translate |
| grey note with "…" in the bar (0.19) | busy: "Connecting…" |
| green tick note in the bar (0.19) | it worked: "Sent to the iPhone", "Sent to PARAGON", "Connected", "Muted" (the green tick keeps its one meaning: done) |
| amber note in the bar, 2 s (0.19) | it did not work and says why: "Could not connect — is it switched on and near?" |
| grey "↑ last: invoice 2026" at the right of the empty field (0.19) | ↑ brings back the last typed text |
| key strip "⌃⌫ Hide" (0.19) | ⌃⌫ hides the chosen line (Settings › Removed › Hidden from the bar) |
| key strip "⌃↩ To iPhone" (0.19) | ⌃↩ sends the chosen file to the iPhone; only when Hand Over is installed |
| key strip "⌘↩ Force quit" (0.19) | ⌘↩ force quits the app on a Quit line, after asking |
| symbol `eye.slash` in Settings › Removed (0.19) | a line hidden from the bar |

## 15. Known limits (0.1)

- Matching is on titles and short names only, not on a link's address; (0.19) snippets are also found by words inside their text, below name matches (4.39).
- Currency rates are fetched when the app starts; an app left running for days does not refresh them. Until the first fetch has worked, no currency answers.
- Time-zone answers know the cities listed in section 5, not every place.
- Snippets never fire while the bar, the fill-in window or Launch Mate's own windows have the keyboard, and not after a click or an arrow key (the Mac gives no way to know where the cursor went).
- A snippet's text is typed as keys; a very slow app may drop letters.
- Alfred workflows that need an argument, a script or several steps are skipped, and their names are not shown.
- The save-problem line is retried only with the owner's next change (and while waiting for the Mac's permission).
- Mixed number signs such as "1,234.5" are read by which sign comes last; "1,234" alone is read as 1.234.

- (0.2) Web searches and addresses need a default browser. A short word of a search hides nothing else: "g" also finds apps starting with g, after the search line.
- (0.2) Battery: only devices that tell the Mac their level show; some headphones report nothing. A Bluetooth device switched off or out of reach does not show.
- (0.2) The speed test is one Apple test of about 20 seconds, not a long measurement; two tests give different numbers. Starting a second while one runs is ignored.
- (0.2) The Alfred warning is a guess from key deletions; a fast app that deletes by itself may set it off, and "I fixed it" clears it.
- (0.2) System Settings pages depend on the macOS version; an unknown page opens System Settings at its start.
- (0.2) The snippet picker key is one fixed key; another app that wins the key (Alfred) leaves it dead.
- (0.3) File search shows only what Spotlight knows: a folder in Spotlight's privacy list, or a disk it does not index, finds nothing. Content search (`in `) works on files Spotlight has read.
- (0.3) An app's last files come from the Mac's own list; an app that does not write to it shows nothing, and the list's format may differ between macOS versions.
- (0.3) The iCloud file travels only as fast as iCloud. Two changes to the same thing on two Macs: the newer wins and the other is lost (its older version stays in the safety copies).
- (0.3) The clocks of the two Macs decide which change is newer; a Mac with a wrong clock may win wrongly.

- (0.4) The Mac mini still has to get the app; it is installed on the MacBook only.
- (0.4) Hyper works on the built-in keyboard and on any plugged-in keyboard, but only while the app runs. A restart of the Mac forgets the key swap until the app starts again. Caps Lock cannot write capitals while Hyper is on.
- (0.4) A key of its own that another app took first does nothing; the row says so in amber.
- (0.4) A Shortcut that asks for input shows its own windows.
- (0.4) The Shortcuts list is up to a minute old when the bar opens.

- (0.19) Nothing new in 0.19 was tried by hand; only the data tests ran and the build. The amber detail words are not in the preview pane.
- (0.19) Translation works only for sv, en and de as the first word, and only for languages the Mac has downloaded.
- (0.19) A slash date needs two-digit day and month, a dotted date needs the year, so `10/2` stays a sum.
- (0.19) Bluetooth connecting gives up after 10 seconds. Timers that ended more than 12 hours ago while the app was closed are dropped. The "received" list is not in the demo copy.
- (0.19) ⌃↩ sends files only, never a folder; hiding works on Mac lines only (not snippets, links or files).

## 16. What later versions will add

- ⌥ Space moving over from Alfred (1.0).
- Currency extras.

### 0.19 review fixes (second reviewer)
- ⌃↩ (send file to iPhone) handled inside the `.control` key block, so it fires.
- Dates: a slash pair is a date only when a year is given or the first number is above 12; otherwise it stays a sum.
- KeyTap counts key-downs; Backspace undo waits 0.15 s and needs the same key count and the same frontmost app; autorepeat never undoes.
- Translate: a newer request cancels the older one (CancellationError); translation lines sort after the ranked lines.
- HandOverTies: received list cached 5 s.
- BarLane: `quit:`, `para:`, `bt:` and typed lines cannot be hidden; an unreadable hidden.json is moved aside, not overwritten.
- Send all empties the collection only after success; eject skips non-local volumes; mute runs on the main actor.


## 4.44 Timer look in the menu bar (0.25)
- Time left: monospaced digits 9 pt semibold, systemYellow, baseline +1; status item 52 pt (70 pt when 1 h or more).
- Sparkle: "✦" in systemYellow, before or after the digits (random), shown 0.9 s, size and opacity follow sin(t/0.9·π); size 6–9 pt, height −1…6 pt at random; next one 3–7 s later (first 2–5 s after the timer starts). Drawn on the flame tick (0.06 s).

## 4.45 Timer colour, last 10 s, switch (0.26)
- Digits and normal sparkle: dynamic orange — day sRGB(0.80, 0.30, 0.00), night sRGB(1.00, 0.58, 0.20).
- Last 10 s of the next timer: sparkle size ×1.4, systemYellow, next one 0.3 s after the previous ends (≈ every 1.2 s).
- UserDefaults `timerSparkles` (default true), Settings › The bar toggle id `timerSparkles`; off = no sparkle ever.

## 4.46 Fix (0.26.1)
- Star drawn into the rocket image (top-right, four-point, 8 pt; 10 pt yellow in last 10 s), alpha = glow; title = digits only; status item length = width of " 00:00" (or " 0:00:00") + 24 pt. Check link amslaunch://timer/<s>. Cause of the bug: growing title overflowed the fixed length and macOS hid the title.

## 4.47 Star above the digits (0.27)
- Status item shows ONE image (imageOnly, title empty): rocket (with its corner star) + digits + a 4-point star r≈2.6 pt at the top edge, x random 10–90 % over the digits, 0.8 s twinkle, next 2–5 s later (0.2 s in the last 10 s). Same colour as the corner star; off with `timerSparkles`. Width unchanged.

- 0.27.2: Hyper own key: HyperTap callback only decides (swallow) and returns; `run(key)` is queued with DispatchQueue.main.async; `saveUses` runs on a utility queue.
- 0.27.1: star-above centre y = height − r − 2 (was − 0.5).

### 0.29.1 fix — finding a mirrored iPad
- A mirrored Sidecar screen is not in `NSScreen.screens`. `SidecarIO.displayID()` now takes: the screen last seen named "Sidecar…", else the only not-built-in mirroring screen, else the one with maker number 1633775724 (Sidecar's on his MacBook; the built-in is 1552). 0.29 required the Mac's own maker number and so never found it: Extended desks stayed mirrored.
- `SidecarIO.keepExtended(left:)`: 1.5 s after a desk (Extended) or ipadext, if the iPad mirrors again, un-mirror and place it again.
- 4.12d4 (0.30.1): AMS Launch Mate itself is left out of the Add app list, of "Use how the windows are now" and of a desk run.
- 4.12d4 (0.30.2): "Use how the windows are now" first adds every running app with activationPolicy .regular, not hidden, not already listed, not Launch Mate, that has a window (AX), then remembers all. Shown also when the setup has no apps. Note: "N remembered · M added · not open: …".

### New key in Settings (0.32)
- In the Settings window (no sheet attached, no key being recorded) the AppDelegate local key monitor turns ⌘N, or N with no modifier while the first responder is not an `NSText` (no text box being typed in), into the notice `newItem`.
- Each page's New button (`newSnippet`, `newLink`, `newShortName`, `newSearch`, `newKey`, `newDesk`) listens with `.onReceive` and runs its own action; only the page on screen exists, so only it reacts. Pages without a New button ignore it. New group stays a click.
- Each of these buttons has the hover help "New — key N or ⌘N". Keys line: "Esc close · ⌘F search" / "⌘1–9 pages · N new" (two lines). Sign "N".

### Settings page keys (0.31)
- ⌘1…⌘9 select `SettingsPage.allCases[0…8]` (snippets, links, searches, shortNames, keys, desks, bar, cloud, alfred): hidden zero-size Buttons with `.keyboardShortcut("<n>", modifiers: .command)` in the SettingsView background.
- While ⌘ alone is held (local `.flagsChanged` monitor, added onAppear, removed onDisappear) the first nine sidebar rows show "⌘<n>" in caption grey at the right (id `pageKey-<n>`).
- Keys line under the version: "Esc close · ⌘F search · ⌘1–9 pages" (id `keysLine`). Sign "⌘1" in Signs in this app.

### Snippet window colour and Save key (0.33, build 58, 16 December 2026)
- `SheetFooter` (all nine Settings sheets): Save shows "⌘↩" in caption, white 70 % (grey on the coloured fill), id `<saveID>-key`; its shortcut is ⌘↩ (`.keyboardShortcut(.return, modifiers: .command)`), so it saves anywhere on the sheet, also inside a TextEditor. A zero-size, invisible second button in Save's background keeps `.defaultAction` (plain ↩ in a one-line field saves, as before 0.33). Cancel shows "esc" in caption secondary, id `<saveID>-cancel`, shortcut `.cancelAction`.
- `ColourField(title, symbol, colour)`: a 30 × 30 pt rounded square (radius 7) in the colour with a white SF Symbol (15 pt semibold), then the label in caption semibold in the same colour, then the field.
- SnippetEditor fields: Name `textformat` violet; Keyword `key.fill` orange; Group `folder.fill` in the chosen group's own colour (blue if none); Say when done `speaker.wave.2.fill` green; Text `doc.text.fill` magenta (Palette.snippets). Text box frame magenta 60 % (was secondary 40 %). Expands while typing switch tinted green.
- Insert buttons, bordered small, tinted: Date blue, Time orange, Clipboard olive, Cursor violet (was titled "Cursor here"; id now `insert-Cursor`), Ask for… coral.
- The caption line "⌘↩ Save · Esc Cancel" under the text box is removed (keys inside their buttons). The TextEditor's own ⌘↩ handler stays.
- Guide: new part "The snippet window" (picture `guide-snippet-editor`, day + night); sign "Save ⌘↩".

### Colour in every edit window (0.34, build 59, 16 December 2026)
- `FieldLabel` is gone; every field in a Settings sheet is a `ColourField` (see 0.33). `ColourSquare(symbol, colour)` = the square alone: 38 × 38 pt (radius 9, symbol 19 pt semibold, no top padding), so it spans the label and its box (0.33 had 30 pt with 2 pt top padding).
- One icon + colour per kind of field everywhere: name `textformat` violet; typed word (keyword, short name, short word) `key.fill` orange; address `link` / `magnifyingglass` blue; Say when done `speaker.wave.2.fill` green; app `square.grid.2x2.fill` indigo.
- GroupEditor: Name; Colour `paintpalette.fill` pink; Typed before every keyword `arrow.right.to.line` blue; Typed after `arrow.left.to.line` indigo.
- LinkEditor: Name; Short name; Web address, app link or folder `link` blue; Say when done.
- SearchEditor: Name; Short word; Address `magnifyingglass` blue; Say when done.
- ShortNameEditor: App (AppChooser inside); Short name.
- KeyEditor: What it opens `arrow.up.right.square.fill` blue — the kind picker AND the chooser (app list, link list, Shortcuts list, Choose…, web field) sit inside it; Say when done; Its key `keyboard.fill` sky.
- DeskEditor: Name; iPad `ipad.landscape` sky; Side `rectangle.righthalf.inset.filled` indigo; Brightness `sun.max.fill` amber (were plain title2 icons in the desk colour); "Apps to open" row = square `square.grid.2x2.fill` indigo + label caption semibold indigo + Add app.

### Free keywords when one is taken (0.35, build 60, 16 December 2026)
- Rule `KeywordIdeas.free(for:in:count:)` (Core/KeywordIdeas.swift), default count 3. Candidates in this order, from the snippet's keyword k: the first character doubled (xat → xxat); k without its last character + the first letter of each word of the snippet's name (xac, xaw, …); the first letter of each name word + k (cxat); k without its last character + a…z. Shorter than 2 characters, k itself and repeats are dropped.
- A candidate is free when what would be typed (group prefix + keyword + suffix) is not the typed keyword of another active snippet, does not start with one (that snippet would fire first) and is not the start of one. Removed snippets do not count.
- SnippetEditor: under the red line "… is already used by “…”." a row (id `keywordIdeas`): grey text "Free instead, click one:" and one small bordered orange button per idea (id `keywordIdea-<keyword>`, monospaced, shows the typed form with the group's signs, hover help "Use … as the keyword"). A click sets the Keyword box to the idea. No row when the rule finds none.
- The other snippet is never changed.
- Check link: `amslaunch://new-snippet?text=…&keyword=…` opens the New snippet sheet with the keyword filled in.
- Test: `KeywordIdeasTests.testFreeKeywordsNearATakenOne`.

### Keyword that starts with another (0.36, build 61, 16 December 2026)
- Why: `Expander.type` looks for a hit after every typed character, so of two keywords where one is the start of the other (xat, xat2) the shorter always fires first and the longer never fires.
- Rule `KeywordIdeas.shadow(of:in:) -> Shadow?` (name and typed keyword of the other snippet, `mineIsLonger`). Counts only when this snippet and the other both have "Expands while typing" on; the other must be active (not removed, group not removed). Groups switched off still count. Equal typed keywords are left to the "already used" rule. When both directions exist, "mine is longer" is reported first.
- SnippetEditor, only when the keyword is not already used: red callout line (id `keywordShadow`), either "<typed> can never fire: “<name>” (<other typed>) fires first while you type." or "<typed> would fire first, so “<name>” (<other typed>) could never fire.", then the 0.35 row of free keywords (`keywordIdeas`).
- Save is refused (does nothing) while the line shows for a new snippet, or for an existing one whose typed keyword (keyword or group) or "Expands while typing" switch differs from when the window opened. An existing snippet that already had the clash and is unchanged in those three still saves.
- Test: `KeywordIdeasTests.testAKeywordThatStartsWithAnotherIsFound`.

### Number keys on snippet results (0.37, build 62, 17 December 2026)
- Rule `NumberKey.target(number:searching:resultCount:) -> .page(i) | .result(i) | .nothing`: not searching → page i (as 0.31); searching → result i when number ≤ result count, else nothing; numbers outside 1…9 → nothing.
- "Searching" = Settings › Snippets is on screen and its search box holds more than spaces (`SnippetSearchState.shared.searching`, set on appear, on every change of the search, cleared when the page goes).
- The hidden ⌘1…⌘9 buttons call `numberKey(n)`, which applies the rule and, for a result, posts `pickResult` (number); SnippetsPage opens `SnippetEditor` for that result (same as a click), not while a sheet or the Options popover is open.
- Check links, test copy only: `amslaunch://snippetsearch?q=<words>`, `amslaunch://numberkey/<n>` (same as ⌘n).
- The first nine result rows show "⌘n" in grey caption at the left, 22 pt wide, before the group dot (0.37.1; 0.37 had it at the right end) (ids `resultKey-1` … `resultKey-9`). Only while searching; a group's list without search shows none.
- While searching, the "⌘n" page hints in the left list stay hidden when ⌘ is held.
- Keys line under the version: "Esc close · ⌘F search / ⌘1–9 page or result · N new".
- Test: `RulesTests.testNumberKeyTakesAResultWhileSearching`.

### Timer plans (0.38, build 64, 17 December 2026)
- Asked by Martin (17 Dec): "Prepare 5m, Work 25, Pause 5, Work 25, Pause 5, Clean up 5" in the rocket timer.
- Data: `TimerPlan` (Core/Plans.swift; id, name, steps, speak, removedAt, changedAt; SyncRecord) in `Library.plans`; `Step` = id, name, minutes (1…600 after `cleaned()`), colour ∈ `TimerPlan.colours` = orange, green, blue, violet, magenta, amber (unknown → orange). Shared file format 5 (was 4) so an older Launch Mate reads the file as "newer" and never writes it without the plans. Merge and stamping as desks.
- First plan: "Focus block", id `focus-block` (same on every Mac, so two Macs never make two), steps Prepare 5 blue, Work 25 orange, Pause 5 green, Work 25 orange, Pause 5 green, Clean up 5 blue (70 min). Added once by `AppModel.addStarterPlanOnce()` when the library has no plan at all (also no removed one) and UserDefaults `planStarterAdded` is not set.
- Running: `PlanRun` (planID, name, a copy of the steps, speak, index, stepEnd) in UserDefaults `planRun` (JSON, ISO dates), via `PlanKeeper`. One at a time; a new start replaces it ("Plan replaced: …"). Rule `PlanRun.advanced(to:)`: while stepEnd ≤ now, next step with stepEnd += its length; past the last step = finished. `skipped(now:)`: next step starts now with its full length; nil after the last step (= finish). Checked every second in the countdown, by the wall clock.
- Step start: NSSound "Glass", then 0.8 s later `Speaker.say("<name>, <n minutes>")` when the plan's `speak` is on (and the global speakWhenDone switch). Catch-up at app start is silent.
- End: the timer-finished window (4.17) with note "<name> is done — all <n> steps."; ended while closed and < 12 h ago: note "It ended at HH:MM, while AMS Launch Mate was closed."
- Menu bar: the plan wins over plain timers for the digits; digit and star colour = step colour (`Palette.nsColour(named:)`, day/night pairs as the SwiftUI palette), orange step keeps the old timer orange. Width unchanged.
- Rocket menu while a plan runs (top): "<name> — <time> left" (grey, timer symbol); one line per step "<name> · <n> min" indented, tick (state on) for done, ▶ play.fill and bold step colour + " — now" for the current; "Skip to <next>" (forward.end; last step: "Skip — end the plan"); "Stop the plan" (stop); separator.
- Bar: `plan:<id>` command lines (keyword "plan", symbol list.number, title "Plan: <name>", detail "<n> steps · <min> min — Prepare 5, Work 25, …", verb Start; ⌘↩ opens Settings › Timer plans); `plan:new` "New timer plan" (verb Open). Running plan (for plan/skip/stop — `PlanAsk.asked`, 3+ letters —, timer words and the empty bar): `plan:skip` "<name>: <step> · step i of n — <time> left" (detail "↩ skips to <next>" / "↩ ends the plan", symbol forward.end) and `plan:stop` "Stop the plan <name>" (symbol stop). The "timer 3" hint line hides while a plan runs.
- Settings › Timer plans (page `plans`, plum 0x9A3D8A / night 0xE48AD6, symbol list.number, after Desk setups — ⌘7): line per plan with name, a strip of coloured blocks 1.6 pt per minute, "<n> steps · <min> min", "Running" when it runs, Edit. Editor sheet 560 pt: Name (violet), Steps header with count, total and Add step; each row ≡ handle (DragGesture in the named space "steps", rows report frames; the row under the pointer is tinted; release → `TimerPlan.move`), number, name, minutes box + stepper (1…600), colour picker + dot, Take out; red line when no step (Save does nothing then); switch "Say each new step out loud"; footer Remove / Cancel / Save. Ids: newPlan, plan-<name>, planName, planAddStep, planStepHandle-n, planStepName-n, planStepMinutes-n, planStepColour-n, planStepRemove-n, planSpeak, savePlan.
- Removed plans in Settings › Removed ("Timer plan", Bring back).
- Check links (test copy only): amslaunch://plan/start (first plan), plan/skip, plan/stop, plan/edit (editor of the first plan). Demo copy: Focus block + Deep work (Work 50, Walk 10).
- Review fixes (0.38): starter stamped 1970 (never beats an edited or removed Focus block from the other Mac); drag target = row middle at drag start + pointer move (the frame moves with the row); minutes box hands over every digit (Save right after typing keeps it); steps scroll above 9 rows (max 380 pt); step strip at most 160 pt; colour picker dots drawn in colour; a plan is cleaned when it starts (iCloud plans); skip/stop lines no longer on the empty bar (a stray Return must not skip); editor says when all voices are off.
- Test: `PlanTests.testPlanRunsStepsInOrder` (order, catch-up after sleep, end, skip, spoken words, drag move, cleaning, file round trip + merge, format 5).

### Plan key, one-minute warning, weekly count (0.39, build 65, 17 December 2026)
- Asked by Martin (17 Dec, "1-3 yes" to my three ideas).
- Hyper B: `AppModel.addFocusKeyOnce()` adds once (UserDefaults `planKeyAdded`) the own key id `key-focus-block`, kind web, target `amslaunch://plan/focus-block`, name "Start Focus block", HotKey(11, 6912), letter B, changedAt 1970 — only if plan `focus-block` exists, no active key uses Hyper B and no key (also removed) has that target.
- `amslaunch://plan/<id or name>` now works in the real app (was test copy only): id, or the name compared with `Match.plain` (percent-decoded); unknown = beep. `plan/start` = first plan; skip, stop, edit as before. Own amslaunch links opened by keys go straight to `AppDelegate.handleLink` (`AppDelegate.ownLink`), never through Launch Services.
- Warning: `Step.warn` (default false; starter Pauses true). `PlanRun.warningDue(now:)` = step.warn, step longer than 60 s, 0 < time left ≤ 60 s, `warnedIndex` ≠ index. Then `warnedIndex` = index (saved), NSSound "Tink", and if the plan speaks `Speaker.say("One minute left")`. Editor: per step a button-style toggle "1 min" (bell.fill / bell.slash, id planStepWarn-n). Sheet 640 pt.
- Weekly count: `PlanDone` (planID, name, at) in `plan-log.json` in the data folder (this Mac only; entries older than 60 days dropped, `PlanLog.trimmed`). Written by `finishPlan` (also after skipping the last step) and by a catch-up at start; a Stop is not counted. `PlanLog.thisWeek` with the ISO calendar (Monday first, the Mac's time zone). Words: "once this week", "N times this week". Shown: Timer plans row (green checkmark.circle.fill "N this week", id planWeek-<name>), bar line detail "Done … · …", rocket menu header "… left · done …", finished-window note "… Done ….".
- Review fixes (0.39): file format 6 (a 0.38 Mac would drop `warn`); `movePlanWarningsOnce` (flag `planWarnMoved`) turns on warn for the Pauses of `focus-block` if its names and minutes are still the starter's and no step warns, stamped now; Hyper B key added 20 s after start when iCloud is ready/off/no folder (up to 6 tries), so the other Mac's keys are merged first; plan link name from the decoded path (no double decoding, "/" kept); unknown plan = beep + the bar opens with "plan"; a plan finished while closed is counted at its end time; bell disabled on 1-minute steps. Known: Hyper B used by another app (Alfred, Raycast) is not seen; a damaged plan-log.json starts a new count.
- Test: `PlanTests.testWarningAndWeeklyCount`.

### Duplicate a plan (0.39.1, build 66, 17 December 2026)
- Asked by Martin ("save templates?" → yes to a Duplicate button). Plan editor, existing plans only: button "Duplicate" (plus.square.on.square, plum, id planDuplicate) top right beside the title. It takes the editor's current draft (cleaned), makes `TimerPlan.duplicate(among:)` — new plan id and step ids, name "<name> copy", then "copy 2", "copy 3" … (names compared with `Match.plain`), no changedAt/removedAt, same steps, colours, warn and speak — closes the sheet without saving and opens the copy as a NEW plan from the sheet's onDismiss (no timer; the button works once per sheet, so a double click makes one copy); "X copy" duplicated again gives "X copy 2" (Cancel = nothing made). Test `PlanTests.testDuplicate`.

### Choose a plan, Save as new (0.40, build 67, 17 December 2026)
- Asked by Martin (17 Dec): "I don't want to start the focus block immediately… go into settings… choose… add new templates and adjust existing ones and save them either just save them or save them as a new template."
- Hyper B: key `key-focus-block` target `amslaunch://page/plans` (`PlanLog.chooserLink`), name "Timer plans". `AppModel.movePlanKeyToChooserOnce()` (flag `planKeyChooser`, set only once the key exists) moves a key still pointing at `amslaunch://plan/focus-block` (stamped now); a key he changed himself is left alone. New installs get the chooser link from `addFocusKeyOnce`.
- Settings › Timer plans: each line starts with a plum borderedProminent small button "Start" (play.fill, id planStart-<name>) → notice `startPlan` (plan id) → `AppDelegate.startPlan` + Settings window closes. The rest of the line still opens the editor.
- Editor footer: `SheetFooter` got an optional second button left of Cancel (`secondTitle/secondSymbol/onSecond`, bordered, page tint, id <saveID>-second). Plans (existing only): "Save as new" (plus.square.on.square) → `draft.cleaned().asNew(among: active names)`: new plan id and step ids, no stamps; keeps the typed name unless another active plan has it (then "… copy", "… copy 2" as `duplicate`); saved, sheet closes; one per click (`savedAsNew`); empty plan = nothing. The plan opened is not changed.
- Duplicate (0.39.1) removed — Save as new replaces it.
- Review fixes: the key move also runs after the first iCloud read (a 0.39 key that arrives later is moved too); a name he gave the key stays; Start on a plan without steps beeps and Settings stays open.
- Test: `PlanTests.testDuplicate` (asNew cases added).

### His colours (0.40.1, build 68, 17 December 2026)
- Asked by Martin: Green = Work, Blue = Pause, Pink = Prepare, Gold = Clean up; "add 1 through 3" (Pink/Gold words, colour follows the name, recolour Focus block).
- `TimerPlan.colours` order green, blue, magenta, amber, orange, violet; `colourWord`: magenta → Pink, amber → Gold (file names unchanged). `colour(forName:)` (Match.plain, prefix): work/focus → green, pause/break/rest → blue, prep… → magenta, clean/tidy → amber, else nil. Editor name box sets the colour on every change when a rule fits.
- Starter: Prepare magenta, Work green, Pause blue (warn), Work green, Pause blue (warn), Clean up amber. `moveFocusColoursOnce()` (flag `planColoursMoved`, at start and after the first iCloud read): focus-block with starter names and exactly the 0.38 colours (`oldStarterColours`) gets the new ones, stamped now. New plan: Work 25 green, Pause 5 blue with warn. Add step: violet, empty name.
- Test `PlanTests.testColoursFollowTheName`.

### Focus timer — the new name (0.41, build 69, 17 December 2026)
- Asked by Martin (17 Dec): name the timers — his pick "Focus timer" (over Pomodoro: fixed 25/5 and a trademark; over Commit timer: unclear; plain "Focus" clashes with Apple's Focus).
- Words changed (code names `TimerPlan`, page id `plans`, links `amslaunch://page/plans`, `amslaunch://plan/<id>`, keyword `plan` unchanged):
  - Settings page title "Timer plans" → "Focus timer" (plum, ⌘7, symbol list.number).
  - Page button "New timer plan" → "New plan"; empty page "No timer plans yet." → "No plans yet."
  - Editor heading "New timer plan" / "Timer plan" → "New focus plan" / "Focus plan"; name label "(the bar line is Focus: name)"; placeholder "e.g. Deep work".
  - Bar: `TimerPlan.title` "Plan: <name>" → "Focus: <name>"; `newLine` "New focus plan", detail "Settings › Focus timer"; empty-plan detail "… Settings › Focus timer".
  - Settings › Removed kind "Timer plan" → "Focus plan".
  - Guide part "Timer plans" → "Focus timer"; signs say "plan" / "focus timer".
- His Hyper B key: `renameFocusKeyOnce()` (flag `planKeyRenamed41`, at start and after the first iCloud read; waits until key-focus-block exists): name "Timer plans" or "Start Focus block" → "Focus timer" via `TimerPlan.renamedKeyName`; any other name stays. Stamped now through `save(key:)`. New keys from `addFocusKeyOnce` are named "Focus timer".
- His plan "Focus block" keeps its name (his data).
- Test: `PlanTests.testFocusTimerWords`.
- Older sections above keep the words of their time ("Timer plans", "Plan: <name>"); from 0.41 the words are as here.

### Plan music and icons (0.42, build 70, 17 December 2026)
- Asked by Martin (17 Dec): "add a link to my focus Spotify list … or even better, choose different Spotify playlists for different focus lists" and "add icons to each and every list".
- Data: `TimerPlan.symbol` ("" = plain `list.number`; else one of `TimerPlan.symbols`, 24 SF Symbols) and `TimerPlan.music` ("" = none, else `spotify:<playlist|album|track|artist|show|episode>:<id>`). `icon` gives the symbol to show. `cleaned()` drops unknown icons and wrong links. `duplicate`/Save as new keep both. Shared file format 7 (was 6).
- `TimerPlan.spotifyURI(text)`: accepts open.spotify.com links (with ?si=…, /intl-xx/) and spotify: addresses; ids letters/digits only (nothing can break the AppleScript); "" → ""; anything else nil.
- Editor (after Name): "Icon" — button "Choose an icon" / "Change icon" (`planIconButton`) opens a popover, 6 × 4 grid of icon buttons (34 × 30 pt, plum; chosen = filled plum, white symbol; ids `planIcon-<symbol>`; a click picks and closes); the field square shows the chosen icon. "Music while it runs (Spotify link — empty = none)" — green music.note square, text box `planMusicLink`, "No music" button `planMusicClear`; a wrong link shows a red line `planMusicWrong` and Save / Save as new do nothing.
- Shown: page row icon (was always list.number) + grey "♪ Spotify" label (`planMusic-<name>`); editor heading; bar line symbol; rocket menu head (was "timer").
- Playing (`App/Sources/Spotify.swift`): on start, plan with music → `Spotify.play` on a serial queue: Spotify not installed → message; not running → opened in the background, wait up to 10 s + 2.5 s; `osascript tell application id "com.spotify.client" to play track "<uri>"`, one retry after 3 s. Success sets `planMusicOn` (UserDefaults). Plan without music started (also replacing one) → pause if `planMusicOn`. Finish and Stop → `pauseIfStartedByPlan` (only when `planMusicOn`; Spotify running). Music he started himself is never paused.
- Never silent: a failure shows in the bar (warn) when it is open, else an NSAlert "The plan runs, but without music" with the reason; for -1743 / not allowed a second button opens Privacy & Security › Automation.
- Info.plist NSAppleEventsUsageDescription now also names Spotify.
- Guide: two lines in Focus timer, sign "♪ Spotify", What's new 0.42. Test `PlanTests.testMusicAndIcon`.
- Review fixes (0.42): `Spotify.wanted` (main thread) = the music the running plan wants; `planMusicOn` is set when play is asked, so Stop during Spotify's start pauses; a queued play checks `wanted` before each try and a play that finishes after Stop is paused at once. A failed play pauses any earlier plan's music and clears the flag. Up to 3 tries 3 s apart; osascript gives up after 60 s. Each problem is told once per run of the app (`told`). `restorePlan`: no saved plan → `forget()`; plan ended while closed within 12 h → pause, older → `forget()` (never pauses music that may be his own). Save / Save as new grey (`SheetFooter.saveDisabled`) while the link is wrong. Host must be spotify.com or *.spotify.com. Known: spotify.link short links not taken; playing a plan replaces what Spotify was playing.
- Step icons (his ask during 0.42, "icons for each step within a list"): `Step.symbol` ("" = by name) and `Step.icon` (own symbol if in `TimerPlan.symbols`, else `TimerPlan.stepSymbol(forName:)`: work/focus laptopcomputer, pause/break/rest cup.and.saucer, prep checklist, clean/tidy archivebox, else timer). `TimerPlan.symbols` now 30 (added checklist, archivebox, timer, figure.walk, bed.double, bubble.left). Editor: 26 × 24 pt icon button left of the step name in the step's colour (`planStepIcon-<n>`), popover "By its name" (`planStepIconByName`) + 6-column grid. Rocket menu: each step item has its icon (the step now keeps ▶). Menu bar: while a plan runs, the step's icon (10 pt semibold, max 12 pt, step colour) between rocket and digits; status item 13 pt wider (also in drawTimerText room).
- Background sounds (his ask during 0.42, "not only Spotify — also waves, noise etc"): `TimerPlan.music` = "sound:<id>" for one of `TimerPlan.sounds` (waves water.waves, rain cloud.rain, white waveform, pink waveform.path, brown waveform.low); `TimerPlan.volume` 5…100 (default 40, clamped in `cleaned`); `musicValue(text)` validates ("" / known sound / Spotify link); `soundID`, `isSpotify`, `musicWord` ("Spotify", "Waves" …). Made in `App/Sources/BackgroundSound.swift` (AVAudioEngine + AVAudioSourceNode, stereo, no files): white ×0.25; pink = Paul Kellet filter ×0.11; brown = leaky integrator ×3.5; waves = brown ×0.8 + pink foam, swell rises in 30 % of a 7–12 s wave and falls in 70 %, level 0.15…1; rain = pink ×0.55 bed + random drops (decay 0.996/sample, panned). Master = volume/100 × 0.6. Measured over 20 s (rms / peak): white .14/.25, pink .19/.90, brown .20/.85, waves .11/.72, rain .11/.55 (before master).
- `BackgroundSound.playForPlan(id?, volume)` on start (nil = silence), Stop and finish (nil); `restorePlan` brings the sound back for a plan still running after a relaunch. Spotify pauses (if it started it) when the new plan has a sound or nothing. Test copies (demo) never play sounds or Spotify.
- Editor: "Sound while it runs" (green music.note square): menu `planSound` Nothing / Spotify playlist / divider / five sounds; Spotify → link box `planMusicLink`; a sound → slider `planVolume` (speaker.wave.1 … speaker.wave.3) and Listen/Stop `planListen` (`BackgroundSound.tryOut` / `endTry`, which brings back the running plan's own sound or silence; also when the window closes or another choice is made). Page label: grey "♪ <musicWord>".
- Start button (his ask: "more round … like Apple or Porsche would design it"): `StartButtonStyle` — 30 pt plum disc, top 75 % → bottom 100 % plum (85 % under the pointer), inner white 35 % ring, outer plum 45 % ring 1.5 pt with 3 pt gap, white play.fill 13 pt bold nudged 1.5 pt right, small shadow, 0.92 scale while pressed. Id still `planStart-<name>`; help "Starts this plan…".

### Keys on every list (0.42)
- Asked by Martin (17 Dec): "add cmd+1-9 + A-Z everywhere in the app". His pick: every list shows ⌘1–⌘9 on its first 9 lines, then ⌥A–⌥Z on lines 10–35. ⌘ letters stay with the Mac (copy, paste, undo, select all …). Lines from the 36th have no key.
- Rule `ListKey` (Core/Sources/LaunchCore/ListKeys.swift): `label(forIndex:)` 0–8 → "⌘1"…"⌘9", 9–34 → "⌥A"…"⌥Z", else nil; `index(forLabel:)` back. `press(keyCode:command:option:control:shift:)` → `.command(1…9)`, `.option(0…25)`, `.control(1…9)` or nil; exactly one of ⌘ ⌥ ⌃, never with ⇧. Digits and letters are read by key code (place on the keyboard, US/Swedish layout), not by the typed character: ⌥A types "å". `index(of:)` → the 0-based line (nil for ⌃).
- **The bar**: rows 10–35 show "⌥A"…"⌥Z" where rows 1–9 show "⌘1"…"⌘9" (right side, grey; the chosen row still shows "↩ verb"; Slim list "kind · ⌥A"). ⌥ + letter runs that line exactly as ⌘n does (as ↩). A letter past the last line is not taken: it types as before (e.g. ⌥E for an accent). ⌥↩ (copy path), ⌥↑ (collect), arrows, Return and Backspace keep their meaning.
- **Settings — the rule** `ListKey.settingsAction(press, textFocused:, pageHasList:)`:
  - ⌃1…⌃9 always open pages 1–9 (Snippets, Links, Web searches, Short names, Keys, Desk setups, Focus timer, The bar, iCloud), also while typing.
  - No text box in focus, page with a list: ⌘1…⌘9 and ⌥A…⌥Z do what a click on row n does.
  - No text box in focus, page without a list (The bar, iCloud, Alfred, Self-check, How it works, What's new): ⌘1…⌘9 still open pages 1–9 (as since 0.31), ⌥ letters do nothing.
  - A text box in focus: nothing changes — ⌘1…⌘9 as before (page, or a snippet result while the snippet search has words, 0.37 `NumberKey`), ⌥ letters type.
- Pages with a list (`SettingsPage.hasList`) and what row n does:
  - Snippets: while searching, result n opens its editor (as 0.37); else group n is chosen (the group column shows the keys; while searching it shows none).
  - Links, Web searches: row n of the list as shown (after the page's own search) opens its editor.
  - Short names, Keys, Desk setups: row n opens its editor.
  - Focus timer: row n STARTS plan n, like its Start button (posts `startPlan` with the plan id); the editor stays a click.
  - Permissions: row n = its "Allow…" button.
  - Removed: row n = its "Bring back" button (the list of removed things; the "Hidden from the bar" part above has no keys).
- Each such row shows its key in small grey text at its left, 22 pt wide (`RowKey`, identifier `rowKey-<n>`, n from 1). Snippet result rows keep the identifier `resultKey-<n>`, now up to 35.
- How: AppDelegate's key watcher (same one as Esc, N, ⌘F) sees the key in the Settings window (no sheet open, no key being recorded): `NSText` first responder = text box in focus. It posts `listKey` (the press) and swallows the key; SettingsView applies the rule and, for a row, posts `rowKey` (0-based) that the shown page acts on (not while its sheet or popover is open). In a text box ⌘1…⌘9 go on to the hidden buttons (0.31/0.37 path), unchanged.
- Sidebar: holding ⌃ shows "⌃1"…"⌃9" beside the first nine pages; holding ⌘ shows "⌘1"…"⌘9" only on a page without a list (identifiers `pageKey-<n>` as before).
- Keys line under the version (`keysLine`): "Esc close · ⌘F search · N new" / "⌘1–9 ⌥A–Z line · ⌃1–9 page" (was "Esc close · ⌘F search" / "⌘1–9 page or result · N new").
- Test `ListKeysTests.testLabelsAndPressesOfEveryLine`.
- Known: letters follow the US/Swedish key places (on a German keyboard ⌥Y/⌥Z swap). Sheets and editors inside Settings have no row keys.
- Review fixes (0.42, second round): the sound restarts by itself after `AVAudioEngineConfigurationChange` (AirPods, another output) and after the Mac wakes; a sound that cannot start (no output) is told (`musicProblem`, once per run) and Listen stays off; the running plan's sound is kept in UserDefaults `planSound` ("id|volume") and comes back at start without waiting for iCloud (`resumeForPlan`), cleared when no plan runs; Save on the plan that runs now plays its new sound and volume at once; the sound kind is a number chosen once (no text compare on the audio thread); the Start disc keeps its hover in a view (`StartDisc`). ⌃1–9 checked free on his Mac (Mission Control desktop keys off). Known: ⌥ letters in the bar take a line when there is one (a ⌥ character with no line still types); keys follow the key's place (US/Swedish), on AZERTY or Dvorak the letters differ.
- Fix round 2 (0.42): a Listen that cannot start brings the plan's own sound back; after a wake or output change the sound tries again after 2 s and then says so (`onLost`); only our own engine's change notice counts; Save on the running plan applies its sound after the save (Spotify or Nothing stops the background sound); a failed resume at start is told.

### Quiet during breaks (0.43, build 71, 17 December 2026)
- Asked by Martin (17 Dec): "idea 1 = yes" — pause the sound during Pause steps.
- `TimerPlan.quietInBreaks` (file key `quiet`, default true — also for plans saved before 0.43); `PlanRun.quietInBreaks` (Bool?, nil in a run saved by 0.42 = off) taken at start; `PlanRun.quietNow` = on and `TimerPlan.isBreak(step.name)`: any word of the name starting with "pause" or "break", or the word "rest" ("Restart" is not a break).
- `AppDelegate.applyQuiet(run)` after every step change (`checkPlan`, `skipPlanStep`): quiet → `BackgroundSound.hush()` (engine stopped, plan sound kept, `hushed`) + `Spotify.hush()` (pause, only music it started; `planMusicHushed` in UserDefaults); else `BackgroundSound.unhush()` (plays the kept sound; told if no output) and either the waiting Spotify playlist (`pendingSpotify`) or `Spotify.unhush()` (`play` = plays on where it paused).
- Start: a plan whose first step is a break starts silent (`playForPlan(quiet: true)`); Spotify waits in `pendingSpotify` until the first non-break step (not kept over a quit). Stop and finish clear `pendingSpotify` and the hushed flags.
- Spotify starting while a break begins: the finished play is paused at once. Listen in the plan window during a break ends in silence (`endTry` keeps it hushed).
- Restore after a quit: in a break → the kept sound is remembered quiet and Spotify hushed; else as 0.42.
- Editor: toggle "Quiet during breaks — steps named Pause, Break or Rest; the sound comes back after" (`planQuietInBreaks`) under Sound while it runs, only when a sound is chosen. A change to the running plan counts from its next start.
- Test: PlanTests.testMusicAndIcon (isBreak, default on, quietNow, old run, old plan).
- Review fixes (0.43): Save on the plan that runs now (notice `runningPlanSaved` → `AppDelegate.runningPlanSaved`) takes its sound, volume and quiet switch into the run at once and stays quiet in a break; a run saved by 0.42 counts as quiet-on (like every plan); the waiting Spotify playlist is kept over a quit (`planMusicPending`); restore outside a break plays the waiting playlist or lets Spotify play on (`unhush`); the 2 s retry after a wake never plays in a break. Known: if he switches Spotify to his own music during a plan, breaks still pause and resume it.

### Ready-made steps, colour dots (0.44, build 72, 17 December 2026)
- `StepChoice` (Core/Plans.swift, SyncRecord): id, name, minutes, colour, removedAt, changedAt. `Library.stepChoices` (file key `stepChoices`), FILE FORMAT 8; a file without the key gets `StepChoice.starters`: step-prepare Prepare 5 orange, step-work Work 25 green, step-pause Pause 3 blue, step-movement Movement 2 magenta (Pink), step-clean-up Clean up 5 orange — stamped 1970, same ids on every Mac. Stamped and merged like plans.
- `StepChoice.step()`: new id, minutes 1…600, warn on when `TimerPlan.isBreak(name)` and minutes > 1. `cleaned()`: name trimmed (empty → Step), minutes 1…600, unknown colour → orange.
- `TimerPlan.colour(forName:choices:)`: an active choice with the same plain name gives its colour; else work/focus green, pause/break/rest blue, move/stretch/walk magenta, prep orange, clean/tidy orange; else nil. `stepSymbol`: move/movement/stretch/walk → figure.walk.
- Plan editor: Add step (id planAddStep) opens a popover: one row per active choice (icon by name in its colour, name, "n min"; ids planPickStep-<name>; a click appends, popover stays), Divider, "Own step" (planOwnStep: empty violet step, closes), "Change these steps…" (planEditChoices) → sheet `StepChoicesEditor` 520 pt: rows icon, name (choiceName-n), minutes box (choiceMinutes-n), colour dots, Take out (choiceRemove-n); Add step (choiceAdd); footer Cancel / Save (saveChoices). `AppModel.save(stepChoices:)`: missing ones get removedAt, others replaced/added, order as shown.
- Step row: the minutes stepper is gone (box only). Colour = `StepColourDots`: six 13 pt circles (green, blue, magenta, amber, orange, violet), the chosen one with a 1.5 pt primary ring, hover word Green/Blue/Pink/Gold/Orange/Violet (id planStepColour-n). The pop-up colour menu and `PlanEditor.dot` are gone.
- Icon field ColourField and its button and popover tiles use amber (`PlanEditor.iconTint`), not the page's plum.
- His Deep work plan is not recoloured.

### Search all SF Symbols (0.45, build 73, 17 December 2026)
- `SymbolPicker` (App/Sources/SymbolPicker.swift) in both icon pop-ups (plan: amber tint; step: step colour). Search box (id symbolSearch), count line, 8-column grid 300×230 pt scrolling (ids symbol-<name>). Empty box = `TimerPlan.symbols` (the 30 from 0.42).
- `SymbolCatalog`: names from /System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/symbol_order.plist minus symbol_restrictions.strings and .rtl names; Apple's search words from symbol_search.plist. Every typed word must start a name part or a search word; at most 600 results. If the system list cannot be read, only the 30 are offered.
- `TimerPlan.isSymbolName` (Core): any lower-case/digit/dot name up to 160 characters is kept (was: only the 30). A name this Mac does not know draws no icon in the menu bar (the time still shows).

### Recent icons, own icons for links and keys (0.46, build 74, 17 December 2026)
- `RecentSymbols` (UserDefaults `recentSymbols`, this Mac, max 16, newest first): every pick in `SymbolPicker` is added. Empty search = recent + the 30 not already in it.
- `Link.symbol`, `OwnKey.symbol` (file key `symbol`, "" = by kind), FILE FORMAT 9. `OwnKey.icon` = own if `TimerPlan.isSymbolName`, else `kind.symbol`.
- `IconField` (amber, like the plan icon field): "Change icon" (id iconButton) opens `SymbolPicker`; "Plain" (iconPlain) clears it. In LinkEditor after the address, in KeyEditor before "Say when done".
- Shown: link → bar `LineIcon` (before the file-icon rule, so a folder link with its own icon shows it) and Links page; key → Keys page and Hyper card.


### Dates always 2026-12-15 (0.47, build 75, 2026-12-19)
- Snippets: {date}, {date:short|medium|long|full} → yyyy-MM-dd; {datetime} → yyyy-MM-dd HH:mm (en_US_POSIX). An explicit pattern ({date:d MMM}) still wins; {time} unchanged.
- Bar date answers: Dates.long = "Weekday yyyy-MM-dd", Dates.short = "Wkd yyyy-MM-dd" (year always shown).
- Screenshot history (ReceivedFiles.when): older than yesterday = yyyy-MM-dd HH:mm.
- Speed window rows and comment sheet: yyyy-MM-dd + time.
- What's new release dates written yyyy-MM-dd.


### Focus timer: splash, several warnings, comments (0.48, build 76, 2026-12-21)
- `TimerPlan.Step.warns: [Int]` (minutes from `warnChoices` 1,2,3,5,10,15, sorted descending); `warn` stays as computed "contains 1" and is still written for older apps; decode: no `warns` → [1] if `warn`. `Step.note` (trimmed in `cleaned()`). Library format 10.
- `PlanRun.warnedMarks` (with `warnedIndex`) = marks given for the step; `warningMark(now:)` = closest due mark (mark·60 < step length, left ≤ mark·60); `giveWarning` marks it and all farther ones. Voice: "One minute left" / "N minutes left".
- `StepSplash` (MacExtras.swift): one borderless screen-saver-level panel per screen, green (done, sound Hero ×3, closes after 8 s) then `then` shows dark yellow (start, Glass ×3, 12 s). Click/any key closes. Shown from `checkPlan` (steps began by clock: done step = the one before the first new step), `skipPlanStep`, `finishPlan` (last step; green only, line "<plan> is finished. Done …"). Not in demo copies, not for a plan that ended while the app was closed (small timer window stays). UserDefaults `stepSplash` (default on), Settings › The bar.
- Rocket menu "Focus timer" submenu: Start <plan> per plan, All focus plans… (page plans).
- Editor: bell menu `planStepWarn-n`, comment field `planStepNote-n`.

### 0.48.1 (build 77, 2026-12-21)
`StepSplash` is always dark yellow; `splash(...)` shows ONE splash per step end with "Next: <name>, <length>" (no `.start` splash any more). Check link splash/done.

### 0.48.2 (build 78, 2026-12-24)
The rocket's menu bar item is `RocketIcon.barWidth` = 18 points long (was `NSStatusItem.squareLength` = 22), at the start and after the last timer ends. The width while a timer runs is unchanged.

### Focus plan editor: bin, plan bar, tinted lines, Info, Undo, start marks, Copy (0.49, build 79, 2026-12-29)
- `TakeOutButton(what:)` (SettingsView.swift): a `trash` symbol alone, 24×24, help "Take this <what> out of the list"; replaces the `Label("Take out", "minus.circle")` buttons in `PlanEditor` (`planStepRemove-n`), `StepChoicesEditor` (`choiceRemove-n`) and `DeskEditor`. `SheetFooter`'s "Remove" keeps `minus.circle` (it moves the whole thing to Removed).
- Core rules (Plans.swift, test `testEditorRules049`): `TimerPlan.starts(steps)` = minutes from the plan's start to each step; `startWords(min)` = "at the start" / "after N min" / from 180 min "after H h MM"; `barParts(steps, width:, gap: 2, least: 6)` = widths in proportion to minutes, never under `least`, widths + gaps = width (no room → equal parts); `copied(steps, at:)` = a copy right below with a new id; `putBack(step, at:, in:)` = Undo, never twice, index clamped.
- `PlanEditor` (sheet 740 pt wide, was 640):
  - Title row: Info button (`planInfo`, not focusable) → popover `planInfoPanel` with `infoLines` (11 lines: Name, Icon, Quiet during breaks, the coloured bar, drag, colour and icon, start mark, bell, speech bubble, bin, right-click). Labels are "Name", "Icon", "Quiet during breaks"; the grey text under the list is gone.
  - Steps header: "N steps · M min in all · ends HH:mm if you start now" (`planTotals`, `TimelineView` every 20 s; "HH:mm tomorrow" when it ends the next day, "yyyy-MM-dd HH:mm" later than that) and `PlanStrip` (`planStrip`, 12 pt high, 2 pt gaps, hover = "n · name · minutes").
  - List: `ScrollViewReader`; height = content height (`StepsHeight` preference) up to 400 pt, then scrolls. `jumpTo` scrolls to a new, copied or brought-back step; `addOwnStep(at:)` also puts the cursor in its name after 0.4 s (`@FocusState focus: .name(id) / .note(id)`). A ready-made step is scrolled to; the pop-up stays open, so the cursor is not moved.
  - Step line: tint of its colour at 13 % with a 4 pt full-colour left edge; a plum 2 pt frame marks where a drag lands; icon white on the full colour; start mark `planStepStart-n` (80 pt, between name and minutes); bell menu 116 pt wide on every line (three or more warnings read "N warnings", the hover help lists them); speech bubble `planStepNoteButton-n` (`text.bubble`, filled in the step's colour when the step has a comment); comment field `planStepNote-n` only when the note has words or the step is in `noteOpen` (steps with a note when the sheet opened, those opened by the bubble, a copied step with a note, and any box that has had the cursor; the bubble closes an empty box again).
  - Bin → `takeOut(id)`: appends the step and its index to `takenOut` and shows `planUndoLine` ("<name> taken out", or "N steps taken out", + `planUndo`) until 6 s after the last bin press (`undoToken`). Undo puts all of them back, newest first, each at the index it left. Save while the line shows saves without them.
  - Right-click (context menu on the line, not inside a text box, where the Mac shows its own text menu; the Info line names ≡ and the number): Copy this step (`copyStep(id)`), Add a step below, Take out. Actions look the step up by id.
- Check links, test copies only: `amslaunch://plan/check-info | check-takeout | check-takeout2 | check-note | check-copy | check-add` (notice `planCheck`).
- File format unchanged (10). How it works and Signs are not updated (paused until 2026-12-31): the guide picture `guide-plans`, the lines of the part "Focus timer" and signs for the bin, the speech bubble on a step, the coloured bar and the start mark are owed.

### 0.49.1 (build 80, 2026-12-29): running step in the rocket menu, Focus timer page columns, target icon
- Rocket menu (`menuNeedsUpdate`): done steps keep the tick and are grey (`secondaryLabelColor`); the running step's item has `view = RunningStepRow(colour:symbol:words:)` (AppDelegate.swift): 30 pt high, a bar in the step's colour inset 6/2 pt with radius 7, white `play.fill`, the step's icon and bold "name · N min — now"; accessibility label "Running now: …". The bar is always the DAY colour (white words on the light night colours are hard to read). The item has no action (arrow keys pass over it); its title is the same words.
- `TimerPlan.plainSymbol` = "target" (was "list.number"), also first in `TimerPlan.symbols`: the Settings page icon, the page heading, the rocket menu's "Focus timer" item, a removed plan's row and every plan with no symbol of its own. The "Steps" square in the plan editor stays "list.number".
- Settings › Focus timer row: name (layout priority 1), music, "N this week", then fixed columns at the right: blocks (136 pt frame, scale min(1.3, 126 / total minutes) pt per minute, each at least 3 pt), "N steps · M min" (118 pt, trailing, shrinks to 80 % before it cuts, `planLength-<name>`), an hourglass that pulses when `planRun.planID` is this plan (22 pt slot, `planRunning-<name>`, help "This plan runs now"), a pencil (24 pt, help "Change this plan"). The whole line still opens the plan.
- A Debug build has the identity `com.schabbauer.AMSLaunchMate.check` (project.yml `configs.Debug`), so a test copy has its own settings store; `AppModel.endStrayCheckCopy()` ends such a copy at once when it has no `AMS_LAUNCH_FOLDER`. After a picture run: `lsregister -u` the build copy and remove `build/check`, so no link `amslaunch://` can reach it.
- Test copies: `AMS_LAUNCH_BEHIND=1` makes `openSettings` order the window to the back without activating the app (pictures while he works; no key can land in it). Check link `amslaunch://plan/check-menurow` writes the running-step bar as Caches/com.schabbauer.AMSLaunchMate/menurow.png.
- `Tools/install.sh` stops before copying when the old copy has not quit (an open rocket menu holds a quit back) and prints "Running: <version>" from health.log.

### 0.49.2 (build 81, 2026-12-29): Focus timer page, ring for the running plan, round Edit button
- His words on 0.49.1's hourglass and bare pencil: "very not nice". He picked look 2 of three pictures of the real app.
- `PlanRowMarks(run:)` (SettingsView.swift) ends each Focus timer row: a 28 × 28 pt place for the ring (kept empty when the plan does not run, so the columns line up) and the Edit mark.
  - Ring (no identifier of its own): 20 pt, line 4 pt, track plum at 22 %, arc plum with round ends from 12 o'clock, filled to 1 − secondsLeft / totalSeconds; the arc is drawn 3.2 % shorter at both ends because the round ends reach 2 pt past it, so the seen share is true and a plan that just started shows a dot. Redrawn every 5 s (`TimelineView`, reads the clock at the redraw). Help: "This plan runs now: 40 min left"; hidden from VoiceOver (the words beside it read "Running now, 40 min left").
  - Edit: `square.and.pencil` 14 pt bold plum in a 28 pt circle of plum at 16 %. Not a button of its own: the whole row opens the plan, as before.
- While a plan runs, the row's "N steps · M min" (118 pt, trailing) is replaced by `PlanRun.minutesLeftWords(secondsLeft)` in plum semibold (`planLeft-<name>`), also redrawn every 5 s. The row has `.alignmentGuide(.listRowSeparatorLeading) { 0 }`, so the line between rows starts at the row's left edge whatever the row holds.
- Core: `PlanRun.secondsLeft(now:)` = the rest of the running step (never below 0, never more than the step is long) + every later step, at most `totalSeconds`; an index past the end counts as the last step. `PlanRun.minutesLeftWords(_:)`: a started minute counts whole, never below "1 min left"; from 180 min "H h MM left". Test `testWhatIsLeft0492`.
- A running plan uses the steps it started with, so the ring and the minutes left follow the run, not later edits of the plan (the blocks show the plan as it is saved).
- Signs owed after 2026-12-31 (How it works is paused): the ring = this plan runs now; pencil on paper in a round button = Edit; the hourglass is gone.

### 0.50 (build 82, 2026-12-29): Focus timer: Pause, 5 more minutes, clock times, plan bar; Stop on the page
His seven picks from a tick form (29 Dec 2026), all built.
- **Pause / Go on** (Core `PlanRun`): `pausedLeft: Int?` = the seconds left of the step when Pause was pressed (at least 1, never more than the step); nil = it runs. `isPaused`. `paused(now:)`, `resumed(now:)` (sets `stepEnd = now + pausedLeft`). While paused: `advanced(to:)` returns the run unchanged, `warningMark` is nil, `stepLeft(now:)` and `secondsLeft(now:)` stand still, `startTimes`/`endTime` are nil. `skipped(now:)` clears the pause (the next step runs). The field is optional in the saved run, so a run saved by 0.49 reads as "not paused".
  - App (`togglePlanPause`, AppDelegate.swift): saves the run (`PlanKeeper`), `checkPlan()` first, then `applyQuiet` (a paused plan is quiet like a break: `BackgroundSound.hush()`, and `Spotify.hushIfPlaying()` — only at the moment of Pause, not when a paused plan is saved or restored — which pauses the plan's music only if it plays right now, so music he paused himself stays paused at Go on; while Spotify is still starting the playlist (`starting`) the pause is noted and `play` takes the music away when it arrives; the answer of a pause that was asked decides by `wantQuiet` (paused now?), so Pause → Go on → Pause in quick order ends quiet; Go on un-quiets unless the step is a break of a plan with "Quiet during breaks"), `updateCountdown`, a soft sound ("Pop" on Pause, "Glass" on Go on). `restorePlan` brings a paused plan back paused and quiet. `runningPlanSaved` keeps a paused plan quiet.
  - Spotify and a long pause: Stop, the end of the plan or a new plan while paused call `Spotify.forget()` (what plays by then may be his own, so it is not paused); whenever the sound comes back (Go on, Skip, the end of a break) and Spotify was closed while the plan had paused its music, the plan's playlist starts anew (`Spotify.hushedButGone` in `applyQuiet`; before 0.50 a break that ended with Spotify closed left the plan silent). A late answer of an older plan's `play` no longer pauses a newer plan's playlist. Known gap: Pause while Spotify is still starting, then quitting Launch Mate before the music arrives, then Go on: Spotify plays what it last had.
  - Menu bar: the digits show `pausedLeft` and stand still, the flame and star stop moving (drawn once); the step's icon beside them is `pause.fill`; no last-ten-seconds blinking. A plain timer running beside a paused plan takes the digits (and blinks in its last ten seconds).
  - Link `amslaunch://plan/pause` (Pause, or Go on when paused).
- **5 more minutes** (`PlanRun.extended(by:)`, `morePlanMinutes`): the running step's minutes in the run's own steps grow by 5 (limit `PlanRun.longestStep` = 600; nil at the limit, the menu line is then disabled with a tooltip), `stepEnd` (or `pausedLeft`) grows by 300 s, the step's warnings come again before the new end, except those whose time is not ahead of what is left now (0:30 left + 5 min = 5:30: "1 minute left" comes again, "10 minutes left" does not). The saved plan is not touched. `checkPlan()` runs first (the clock does not tick while the menu is open) and the line carries the step's index: if that step ended meanwhile, nothing is added. Link `amslaunch://plan/more`.
- **Rocket menu** (`menuNeedsUpdate`), top to bottom while a plan runs: head "<plan> — <time> left · ends HH:mm · done N this week" (paused: "<plan> — paused · done …"); `PlanBarRow` (20 pt high; bar 8 pt, 14 pt in from both sides; `TimerPlan.barParts(gap: 2, least: 3)`; done steps at 30 %; the mark = a 3 pt upright line in the text colour, 16 pt high, at `share(now:)` of the bar's width); the steps (done: tick, grey; running: `RunningStepRow`, paused it shows `pause.fill` and "<step> · paused, <time> left"; coming: "<step> · N min · HH:mm", the time grey, from `startTimes(now:)`); "Pause the plan" / "Go on"; "5 more minutes for <step>"; Skip; Stop.
- **Settings › Focus timer**: the round button of the running plan is Stop (`stop.fill`, identifier `planStop-<name>`, notification "stopPlan" with the plan's id → `stopPlan()` only if that plan runs; Settings stays open). `onRowKey` posts the same notification as the button. Blocks: the running plan draws `run.steps` (so 5 more minutes show), steps before `run.index` at 28 %. Text while paused: "Paused · 40 min left"; the ring holds a 7 pt `pause.fill`. Hover: `hovered` plan id → the line's button gets a 7 pt rounded plum background at 10 %.
- Bar ("plan", "timer"): the plan line uses `stepLeft(now:)` and says "paused, " when paused.
- Test copies: `amslaunch://plan/check-menu` writes the plan's part of the rocket menu as Caches/com.schabbauer.AMSLaunchMate/menu.png, drawn from the real menu's items (`menuSketch`; a menu cannot be opened for a picture without taking the keys); `plan/check-hover` lights line 2.
- Test `testPauseMoreMinutesClockTimes050`.
- Owed after 2026-12-31 (How it works is paused): the Focus timer part's lines and picture; signs: two bars = paused, white square in the round button = Stop, the upright mark on the plan bar, pale blocks = done.

## 0.50.1 (83), 1 January 2027 — search in every long list
- `App/Sources/SearchPick.swift` (copied unchanged from AMS-Claude-Rules). `SearchPickButton`: `keyLink` and `keyShortcut` (Key editor; label "Choose a link…/Shortcut…" until chosen; a link that was removed stays listed as "A removed link"), `snippetGroup`, `speedPickPlace` (speed test comment). While a list is open, esc closes only the list and ↩ / ⌘↩ do not save the sheet; key recording stops.
- Focus plan editor, Add step pop-up: above 10 ready-made steps a field `planStepSearch` (same matching and order as SearchPick; ↩ adds the first hit). The rows keep their icons, colours and minutes.
- The app lists (AppChooser) and icon picker had search already. The menu bar's Focus timer submenu stays a system menu.
- Tests: `Tests/Pick` (scheme "AMS Launch Mate Tests", no window), Core `PickLinesTests`, `Tests/Screen` (scheme "AMS Launch Mate Screens"; opens windows, run only when the Mac is free).
- Fix round (same version): SearchPick 1.1. The Focus plan editor too waits (esc, ↩, ⌘↩) while the Add step pop-up is open.
