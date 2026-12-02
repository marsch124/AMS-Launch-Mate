# AMS Launch Mate

A launcher for the Mac that lives in the menu bar. Two taps on ⌘ open a bar: type to find apps, links, snippets and Mac commands, or get the answer to a sum, a unit, a currency or a time zone. Typing a snippet's keyword in any app replaces it with your text.

This is a personal app, made for one person's own Mac. It is not on the App Store or TestFlight.

Version 0.5 (build 9), 2 December 2026. New in 0.5: type timer 3 for a 3 minute timer. New in 0.4: a key of its own for any app, link, folder, web address or Apple Shortcut; the Hyper key on Caps Lock; a card of your keys; Apple Shortcuts in the bar. The full description is in [Docs/SPEC.md](Docs/SPEC.md).

## Build and install

Needs Xcode and [xcodegen](https://github.com/yonaskolb/XcodeGen).

```
Tools/install.sh
```

It builds from nothing, puts the app in `~/Applications` and opens it. The first start asks for two permissions in System Settings: Input Monitoring (to notice keys) and Accessibility (to type).

## Tests

```
swift test --package-path Core
```

## Your data

Everything you make lives on your Mac, in `~/Library/Application Support/AMS Launch Mate` (the file, a safety copy and one dated copy per day for 30 days). It is never in this repository.
