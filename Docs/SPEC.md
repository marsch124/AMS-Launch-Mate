# AMS Launch Mate — specification

Version 0.1 (build 1), 2 December 2026. Native Mac app, macOS 15 or newer. Written from the code; every number below is the number in the code.

## 1. Purpose

A launcher that lives in the menu bar. Two quick taps on ⌘ open a bar. Typing in the bar finds apps (the owner's own "AMS …" apps first), links (web pages, pages inside apps, folders), snippets, Mac commands and Launch Mate's settings, and answers sums, units, currency and time zones. Separately, typing a snippet's keyword in any app replaces it with the snippet's text.

A personal app. It is installed straight on the Mac, not through TestFlight.

## 2. Installing and keeping it running

- `Tools/install.sh` builds from nothing (needs xcodegen), quits a running copy politely, copies the app to `~/Applications/AMS Launch Mate.app`, opens it and checks that it runs under the keeper.
- The app has no Dock icon and no window of its own at start (`LSUIElement`). Its place is the menu bar icon (SF Symbol `sparkle.magnifyingglass`), saved at position 310 so it sits right of Tidy Bar's line.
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

## 4. The bar

### 4.1 Opening and closing

- Two clean taps on ⌘ (either ⌘ key): press, let go, press, let go. A tap may be held at most 0.3 s; the pause between the taps at most 0.35 s. Any other key, mouse click or modifier (⇧ ⌃ ⌥) in between starts again. The same gesture closes the bar.
- Also from the menu bar menu ("Open the bar") and `amslaunch://bar`.
- A floating panel that takes the keyboard without bringing the app to the front, so the app the owner was in stays in front. It sits on the screen where the mouse is, centred, its top edge 20% of the visible height below the top. Width 640 pt (780 pt in the preview look). It closes when it loses the keyboard, on Esc, or after a pick.
- The field says "Type a name, a sum or a snippet". At the right: "⌘ ⌘" in grey, or a green "Copied" with a tick for 0.7 s before the bar closes.
- Apps are rescanned when the bar opens, if the last scan is more than 60 seconds old.

### 4.2 Keys

| Key | Does |
|---|---|
| ↑ / ⇧Tab | previous line (from the first, goes to the last) |
| ↓ / Tab | next line (from the last, goes to the first) |
| ↩ | the chosen line's action |
| ⌘↩ | the other action (see the table below) |
| ⌘1 … ⌘9 | the action of that line, as ↩ does |
| click on a line | as ↩ |
| Esc | close |

Up to 9 lines show. The chosen line shows "↩ " and its verb; the others show "⌘n" (n = their place in the list).

### 4.3 Kinds of lines

| Kind | Colour | Symbol | Detail (grey words) | ↩ | ⌘↩ |
|---|---|---|---|---|---|
| App | violet | the app's own icon | "Your app" for AMS apps, else "App" | Open | Show in Finder |
| Link | orange | globe (web), app.badge (page in an app), folder | the address or path | Open | Copy the address (bar shows "Copied") |
| Snippet | magenta | text.cursor | the text, line breaks as " ⏎ " | Type it | Copy the text, placeholders filled in (a {clipboard} is read; {ask} fields are left empty) |
| Command | indigo | moon, lock, trash, xmark.circle, gearshape | what it does | Run | Run |
| Answer | blue | equal.circle | the sum or conversion as typed | Copy | Copy |

- A short name or a snippet's typed keyword shows as a grey capsule after the title ("what you type").
- Colour of a kind shows in the Coloured groups look (headings, tinted icons) and in the preview look (tinted icons, kind word in the panel). In the Slim list the icons are grey and each line names its kind instead ("App · ⌘2").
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

In the look "Coloured groups" the lines stand group by group (the group of the best line first); ↓, ↑ and ⌘1–9 follow that order, so the numbers always run down the screen.

### 4.5 Empty bar

Nothing typed: no answer; the lines that were ever picked, most picks first, then most recent, then title; at most 9.

### 4.6 The three looks (Settings › The bar)

The look is kept in the Mac's own settings for the app and applies at once, even while the bar is open. The bar starts with Coloured groups.

1. **Slim list** — one list; each line has a grey icon and, instead of its ⌘ number alone, its kind: "Link · ⌘3".
2. **Coloured groups** — lines gathered under a coloured heading per kind (Apps, Links, Snippets, Commands, Answer); the kind of the best line first; inside a kind the order of the ranking is kept. The ⌘ numbers stay the lines' places in the ranking, so with mixed kinds they may not run 1, 2, 3 down the screen.
3. **List with a preview** — 780 pt wide; the list on the left, a panel 300 pt wide on the right for the chosen line: icon, name, kind word in its colour, the app's path or the address or the snippet's text (up to 9 lines) or the command's words; "You type" with the capsule; "Picked n time(s)". Under both, a strip of the keys for that kind of line (for example "↩ Open · ⌘↩ Copy the address · ↑ ↓ Move · Esc Close").

## 5. Answers: sums, units, currency, time zones (`Calc.swift`)

The text must be at most 100 characters and 30 words. Tried in this order: time zone, conversion, sum. The first that fits shows as the answer line; if none fits, no answer line.

**Sums.** Numbers with a decimal point or comma (the mixed form "1,234.50" or "1.234,50" is read by which sign comes last), and spaces between thousands ("1 000 + 2 500"). Operators `+ - * / × ÷ ^`, brackets, unary minus, `%` and `of`. Usual order: ^ before × ÷ before + −; ^ is right to left (`2^3^2` = 512). Percent: "15% of 240" = 36; "240 + 15%" = 276 (percent of the left side); "240 − 15%" likewise; "5%" alone is no sum. At least one operation is needed, so a lone number is no answer. Division by zero, results of 10^15 or more, and more than 120 pieces give no answer. The result has at most 6 decimals, no trailing zeros, with the Mac's decimal sign and no thousands signs.

**Units** ("5 km in mi", "5 km to mi"): length (mm cm m km in ft yd mi), weight (g kg lb oz), volume (ml cl dl l cup tbsp tsp gal fl oz), speed (km/h mph m/s knot), area (m² km² ha acre), time (s min h d week), temperature (c f k, "°" allowed). Long names and plurals work (inches, feet, kilometres, pounds, hours …). Different families (kg in km) give nothing. Result: 2 decimals (4 when below 1) without trailing zeros, with the unit's symbol.

**Currency** ("100 usd in sek", "$50 in eur", "200 kr in eur"): three-letter codes in any case, and the signs $ € £, "kr" (SEK), and the words dollar(s), euro(s), krona, kronor. Needs a rate for both currencies; without one, nothing shows. Result: 2 decimals, thousands separated by spaces, plus the currency code; the grey words say "100 USD in SEK". Rates: see below.

**Time zones** ("3pm in Tokyo", "15:30 London in New York", "time in Sydney", "now in Tokyo"). The clock is "15:30", "15.30", "3pm", "3 pm", "3:30pm". Without a source city, the Mac's own time zone is the source. Result "HH:mm City", plus a weekday in brackets ("(Wed)") when the day there differs from the day here. Cities known (and some other names): Tokyo, New York (nyc), London, Paris, Berlin, Stockholm, Norrköping, Oslo, Copenhagen, Helsinki, Madrid, Málaga, Rome, Lisbon, Amsterdam, Vienna, Zurich, Athens, Istanbul, Moscow, Reykjavik, Dubai, Mumbai (delhi, india), Bangkok, Singapore, Hong Kong, Shanghai (beijing), Seoul, Sydney, Melbourne, Auckland, Los Angeles (la), San Francisco (sf), Chicago, Denver, Toronto, Vancouver, Mexico City, São Paulo, Buenos Aires, Cairo, Johannesburg, Nairobi, Honolulu, and UTC, GMT, CET, EST, PST.

**Rates.** The European Central Bank's public daily file (`https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml`), fetched once when the app starts, only if the saved file `rates.json` is older than 12 hours; the request carries only a plain client name, nothing about the owner. A fetch is kept only if it holds more than 5 currencies. Euro is added at 1. Until a first fetch has worked, currency answers do not show (units and times do).

## 6. Snippets

### 6.1 What a snippet is

Name, keyword (may be empty), text, group, "Expands while typing" (default on). A group has a name, a colour (one of violet, magenta, blue, orange, green, red, amber, indigo, pink, brown; the next new group gets the first colour not yet used), a prefix and a suffix typed before and after every keyword of the group, and an on/off switch.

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

The snippet editor has five buttons that add a placeholder: Date, Time, Clipboard, Cursor here, Ask for…; and says "Asks for: …" under the text. ⌘↩ saves; Esc cancels.

### 6.5 Off in apps

Snippets › "Off in apps…": a list of apps where no keyword expands (stored by the app's bundle name). "Add app…" picks from the apps on the Mac; "Remove" takes an app off the list (this list is a setting, not one of the owner's things).

### 6.6 Editing

- Snippets page: a column of groups (colour dot, name, number of snippets, On switch), the snippets of the chosen group (name, keyword capsule or "bar only", first line of the text), "Search all snippets" (name, keyword or text, across groups; a dot shows the group). Buttons: Off in apps…, Edit group, New snippet; "New group" under the groups.
- Snippet without a name: the first line of its text (40 letters), else "Untitled". Group without a name: "New group".
- "Remove" hides; see 10.

## 7. Links and short names

- A **link**: name, short name (may be empty), target. Kind from the target: starts with `/` or `~` → folder or file; starts with `http://` or `https://` → web page; anything else → page inside an app (for example `amspara://capture`). "Choose a folder or file…" fills in the path; "Try it" opens the target before saving. A link without name gets its target as name.
- A **short name for an app**: choose an app on the Mac and type a few letters. Typing them puts that app first (worth 200). If an app has two short names, the first counts. Short names are not checked for duplicates.
- A link's short name works the same way.
- Apps are found in `/System/Applications` (and Utilities), `/Applications` (and Utilities), `~/Applications`, `/System/Library/CoreServices/Applications`, one folder level down, and Finder.

## 8. Mac commands

| Line | Does | Asks first |
|---|---|---|
| Sleep | puts the Mac to sleep (`pmset sleepnow`) | no |
| Lock the Mac | sends ⌃⌘Q (the Mac's Lock Screen key); needs Accessibility | no |
| Empty the Bin | asks Finder to empty the Bin (the Mac asks once for the right to control Finder) | yes: "Everything in the Bin is deleted for good. This cannot be undone." |
| Quit all apps | asks every open app with a Dock icon to quit, except Launch Mate and Finder; apps with unsaved work ask themselves | yes |
| Launch Mate settings | opens the settings window | no |

## 9. Bring over from Alfred

Settings › Bring over from Alfred. Copies; Alfred is never changed.

- Where: Alfred's sync folder if set (read from Alfred's own preferences), else `~/Library/Application Support/Alfred/Alfred.alfredpreferences`. If neither exists: "Alfred's settings were not found on this Mac."
- **Snippets**: each folder in `snippets` becomes a group (name = folder name, id `alfred-group-<name>`, prefix and suffix from Alfred's folder settings, the next unused colour); each snippet file becomes a snippet (id `alfred-<uid>`, name, keyword, text; "do not auto expand" becomes "Expands while typing" off). `{clipboard:3}` becomes `{clipboard}`; other text is copied as written. "Emoji Pack" is skipped when "Also the emoji pack" is switched off (on by default).
- **Workflows**: only simple ones become links: a keyword input that takes no argument, joined directly to "open a URL" (not when the address holds `{query}` or `{var:`) or "open file or folder" (one link per path; id `alfred-link-<folder>-<uid>`). All other workflows are skipped; their names are collected but not shown in 0.1.
- **Merging**: only what is not already here by id is added, so a second run adds only what is new, never overwrites what was edited, and never brings back what was removed.
- The page first says "Would add n snippets in n groups and n links." (or "Everything is already here."), and after the run "Added …".
- Before anything is added, the file as it was is written to `Safety copies/before-bringing-over-YYYY-MM-DD-HHMMSS.json`. If that cannot be written: red "Could not write the safety copy. Nothing was changed." These "before" copies are never cleared by the 30-day rule.

**Groups that start switched off.** A brought-over group with nothing to type first (no prefix) that holds at least one snippet which expands while typing and whose keyword starts with a letter or digit starts switched off (`AlfredImport.startsOff`). Reason: Alfred only expands by itself when that is switched on there, and plain-letter keywords would fire at the start of ordinary words. The snippets are still found in the bar. To use the group while typing: Edit group, add a sign to type first, switch it on. The Alfred page says so.

## 10. Settings pages

Window about 860 × 580 pt (at least 820 × 540), sidebar 200 pt, the version "Version 0.1 (1)" under it. Pages, each with its own colour: Snippets (magenta), Links (orange), Short names (violet), The bar (blue), Bring over from Alfred (indigo), Permissions (green), Removed (brown), How it works (amber), What's new (pink).

- Sheets all have Cancel and Save (Done on lists); ⌘↩ saves a snippet; Esc cancels.
- **Removed**: groups, snippets, links and short names that were removed, newest first, each with "Bring back". Nothing is deleted: Remove sets a "removed" date. A removed group hides its snippets (they are not marked; bringing the group back returns them).
- **The bar**: three looks as buttons, a line about the two taps and Esc, the switch Open at login.
- Red line on top: "Could not save your things. Nothing is lost while the app stays open." (the next change tries again; also tried every 2 seconds while the app waits for the Mac's permission). Amber line on top: the file could not be read and a safety copy is in use.

The menu bar menu: Open the bar (tip "Or tap ⌘ twice"), New snippet…, How it works, "Version 0.1 (1)", Settings… (⌘,), Quit AMS Launch Mate (⌘Q); above them, when needed, a red "Could not save your things" and an amber "Allow keys and typing…".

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

**File format 1**: `format`, `groups` (id, name, colour, prefix, suffix, isOn, removedAt), `snippets` (id, groupID, name, keyword, text, auto, removedAt), `links` (id, name, keyword, target, removedAt), `shortNames` (id, short, appPath, removedAt), `offApps` (bundle names). Dates as text with thousandths of a second (`2026-12-02T07:53:10.123Z`); whole-second dates are read too. A missing value gets its default; a value of the wrong kind is an error, so a damaged file is noticed and never read as empty.

**Loading**: the file; if it cannot be read or has no groups, it is put aside and the safety copy is tried, then the dated copies, newest first; if none is good, a first start (one empty group "My snippets", magenta). An amber line says which copy is in use.

**Saving**: a good file is first copied to the safety copy and, once a day, to the dated copy; then the new file is written in one piece. A library with no groups never replaces a good file. Everything the owner changes saves at once. The first start writes the file at once.

## 12. Check links and test mode

`amslaunch://…` (for checks and pictures): `bar?q=text` (opens the bar with that text), `close`, `settings`, `page/<name>` (snippets, links, shortNames, bar, alfred, permissions, removed, guide, news), `look/<slim|groups|preview>`, `day`, `night`, `system`, `fillin` (shows the fill-in window of the first fill-in snippet), `windows` (writes the window numbers of the bar, the fill-in window and the settings window to `~/Library/Caches/com.schabbauer.AMSLaunchMate/windows.txt`).

Environment:
- `AMS_LAUNCH_FOLDER=<folder>`: all data in that folder instead of the real one; the app then shows a Dock icon, never watches the keyboard, never uses the keeper, never fetches rates, and the bar stays open when another window is clicked.
- `AMS_LAUNCH_DEMO=1`: invented snippets (Letters: Kind regards `;reg`, Reply: thank you, Today's date, Return address; Signs), links (Reading list `rl`, Weather page, Recipes folder, Capture a task), one short name (`rem`), invented picks, round-number rates, and only Apple's own apps in the list.

## 13. Tests

`swift test --package-path Core` runs the data tests of the Core package: answers (Calc), ranking, double tap, keywords, placeholders, typing plan, safety copies and loading (Rules), and Alfred reading and merging. Screens are checked by hand with test mode.

## 14. Signs

| Sign | Means |
|---|---|
| violet / orange / magenta / indigo / blue line or heading | an app / a link / a snippet / a Mac command / an answer |
| grey capsule with letters | what you type: a short name or a snippet keyword |
| ↩ and a verb on the chosen line | what Return does (Open, Type it, Run, Copy) |
| ⌘1 … ⌘9 | that line's own key |
| ⌘ ⌘ | two taps on ⌘ |
| coloured dot | a snippet group |
| "bar only" | a snippet that is found in the bar but not typed by keyword |
| green tick | allowed, copied, done |
| amber triangle or amber words | needs attention |
| red words | something went wrong |
| magnifier with a sparkle in the menu bar | the app's menu |

## 15. Known limits (0.1)

- Matching is on titles and short names only, not on a snippet's text or a link's address.
- Currency rates are fetched when the app starts; an app left running for days does not refresh them. Until the first fetch has worked, no currency answers.
- Time-zone answers know the cities listed in section 5, not every place.
- Snippets never fire while the bar, the fill-in window or Launch Mate's own windows have the keyboard, and not after a click or an arrow key (the Mac gives no way to know where the cursor went).
- A snippet's text is typed as keys; a very slow app may drop letters.
- Alfred workflows that need an argument, a script or several steps are skipped, and their names are not shown.
- The save-problem line is retried only with the owner's next change (and while waiting for the Mac's permission).
- Mixed number signs such as "1,234.5" are read by which sign comes last; "1,234" alone is read as 1.234.

## 16. What later versions will add

- File search.
- The Hyper key, keys of their own for apps, Apple Shortcuts.
- Where the file lives: a shared place so a second Mac gets the same snippets and links (0.1 keeps it on this Mac).
- Currency extras.
