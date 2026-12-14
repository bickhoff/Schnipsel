<p align="center">
  <img src="docs/icon.png" width="128" alt="Schnipsel icon">
</p>

<h1 align="center">Schnipsel</h1>

<p align="center">
  <b>English</b> · <a href="README.de.md">Deutsch</a>
</p>

<p align="center">
  Your clipboard history on <kbd>⌘1</kbd> – fast, beautiful and entirely on your Mac.
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/badge/Download-DMG-0A84FF?logo=apple&logoColor=white" alt="Download"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-111?logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-555" alt="Universal">
  <a href="LICENSE.md"><img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-2EA44F" alt="License: PolyForm Noncommercial"></a>
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#keyboard-shortcuts">Shortcuts</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="#building">Building</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="#license">License</a>
</p>

<p align="center">
  <img src="docs/en/demo.gif" width="640" alt="Demo: ⌘1 opens Schnipsel at the text cursor, 1 pastes the first item, typing searches and ↩ pastes the match">
</p>

Schnipsel (German for “snippet”) remembers everything you copy and brings it up with <kbd>⌘1</kbd> right at your text cursor.
Press <kbd>1</kbd>–<kbd>9</kbd> to paste an item – **without formatting** by default.

## Features

- **At the text cursor:** the panel appears exactly where you’re typing.
- **Paste without formatting** with <kbd>1</kbd>–<kbd>9</kbd> (or <kbd>⌘1</kbd>–<kbd>⌘9</kbd>) or <kbd>↩</kbd>. Hold <kbd>⇧</kbd> to keep the formatting; the default can be flipped.
- **Screenshots** show up in the history automatically, even when macOS saves them as files (optional).
- **A list that grows:** the panel grows as you scroll; nothing is deleted automatically.
- **Search** by just typing – case and accents don’t matter.
- **Preview** with <kbd>Space</kbd>: full text, code, images, colors (HEX, RGB, HSL), and files with a Quick Look preview – a PDF shows its first page.
- **Text in images** (Live Text, on device): images become searchable, <kbd>⌥</kbd> + number pastes their text.
- **Pin** with <kbd>⌘P</kbd>: important items stay on top with a fixed number.
- **Drag & drop** into any app.
- **Works in Spotlight**, Alfred and Raycast too.
- **Actions with <kbd>⌘K</kbd>:** fix, summarize, rephrase or translate text with Apple Intelligence, entirely on device (macOS 26 and later).
- **Lift subject** (<kbd>⌘F</kbd>), **QR code** (<kbd>⌘J</kbd>) and **AirDrop** (<kbd>⌘⇧A</kbd>) straight from the history.
- **Paste stack:** select several items (<kbd>⇧↑↓</kbd>), then every <kbd>⌘V</kbd> pastes the next one.
- **One-time codes** are detected, shown with a countdown and deleted after two minutes.
- **Touch ID** for locked items (<kbd>⌘L</kbd>); **passwords** are opt-in and stored in the Keychain.
- **Detected data:** dates, addresses, phone numbers and invoices become clickable actions.
- **iPhone camera:** scan documents with your iPhone – the text lands in the history.
- **Screenshot manager:** all your screenshots sorted by topic using text recognition, object detection and Apple Intelligence. <kbd>Space</kbd> opens the selected one in Quick Look, just like in Finder; <kbd>←</kbd> <kbd>→</kbd> browse.
- **Recap:** a dashboard of your usage – where from, when, and how much typing time you saved.
- **Liquid Glass** on macOS 26, trackpad haptics and fluid animations.
- **English and German:** the app follows your system language.
- **Private:** everything stays on your Mac. Content that password managers mark as confidential is never saved.
- **Lightweight:** practically no CPU time when idle and around 18 MB of memory.

<p align="center">
  <img src="docs/en/search.jpg" width="420" alt="Search">
  <img src="docs/en/preview-image.jpg" width="420" alt="Preview with recognized text">
</p>

### Screenshot manager

Every screenshot in your screenshot folder, sorted by topic automatically (invoices, code, chats, error messages …), grouped by time and searchable by the text they contain. Text recognition, object detection and Apple Intelligence all run on your Mac.

<p align="center">
  <img src="docs/en/screenshots.jpg" width="640" alt="Screenshot manager with topics and time sections">
</p>

### Recap

How much you copy, where from, when, and how much typing time Schnipsel saves you.

<p align="center">
  <img src="docs/en/recap.jpg" width="640" alt="Recap dashboard">
</p>

## Keyboard shortcuts

| Key | Action |
| --- | --- |
| <kbd>⌘1</kbd> | Open and close the history (configurable in Settings) |
| <kbd>1</kbd>–<kbd>9</kbd> | Paste item |
| <kbd>⌥</kbd> + <kbd>1</kbd>–<kbd>9</kbd> | Paste the recognized text of an image |
| <kbd>⇧</kbd> + <kbd>1</kbd>–<kbd>9</kbd> or <kbd>↩</kbd> | Paste with formatting (or without, depending on the setting) |
| <kbd>↑</kbd> <kbd>↓</kbd> | Select |
| <kbd>↩</kbd> | Paste selection |
| <kbd>Space</kbd> | Preview |
| Typing | Search |
| <kbd>⌘P</kbd> | Pin or unpin |
| <kbd>⌘K</kbd> | Actions and Apple Intelligence |
| <kbd>⌘L</kbd> | Lock with Touch ID |
| <kbd>⇧</kbd> + <kbd>↑</kbd> <kbd>↓</kbd> | Select for the paste stack |
| <kbd>⌫</kbd> | Remove item (when the search is empty) |
| <kbd>esc</kbd> | Close preview, search or panel |

In the screenshot manager, <kbd>Space</kbd> opens the selected screenshot in Quick Look and <kbd>←</kbd> <kbd>→</kbd> browse.

## Installation

1. Download the latest `Schnipsel-x.y.z.dmg` from [Releases](../../releases).
2. Open it and drag **Schnipsel** onto **Programme** (the Applications folder).
3. Schnipsel isn’t notarized by Apple, so on first launch macOS says it couldn’t verify the app: click **Done**, then **Open Anyway** under **System Settings → Privacy & Security**.
4. In the Settings window that opens on first launch, click **Allow…** next to **Accessibility** and turn Schnipsel on. Without this permission Schnipsel can only copy, not paste.

The DMG also contains an illustrated setup guide in English and German.

**Requirements:** macOS 14 Sonoma or later, Apple silicon or Intel. Apple Intelligence actions need macOS 26 and a Mac that supports Apple Intelligence; everything else works without it.

### Permissions

| Permission | Used for |
| --- | --- |
| Accessibility | Pasting via a simulated <kbd>⌘V</kbd> and finding the text cursor |
| Desktop / Documents / Downloads | Reading screenshots from your screenshot folder |
| Camera | Only for “Import from iPhone” (Continuity Camera) |

## Privacy

- Schnipsel makes **no network connections of its own**: no analytics, no telemetry, no cloud.
- History, statistics and the screenshot index live in `~/Library/Application Support/Schnipsel` and are readable only by your user.
- Text recognition, object detection and Apple Intelligence run on device.
- Content that password managers mark as confidential is never saved. If you explicitly choose to keep passwords (opt-in), they go to the Keychain, never the history.

## Building

The Command Line Tools are enough (`xcode-select --install`); Xcode isn’t required.

```bash
./build.sh
```

This produces `build/Schnipsel.app` (Apple silicon + Intel) and `build/Schnipsel-<version>.dmg`.

```bash
./test.sh
```

runs the tests. A GitHub workflow builds and tests every push and pull request.

### Translations

The German strings in the code double as localization keys; the English ones live in `Resources/en.lproj/Localizable.strings`.

```bash
python3 Tools/localize.py
```

reads the keys from the compiler and reports missing or unused translations.

### Publishing a release

1. Bump the version in `Resources/Info.plist` and update `CHANGELOG.md`.
2. Run `./build.sh` on your own Mac so the release is signed with your certificate (see below).
3. Tag `vX.Y.Z` and upload `build/Schnipsel-X.Y.Z.dmg` as a release.

### Code signing

Without an Apple Developer account, `build.sh` signs ad hoc. The Accessibility permission then applies to that exact build only and must be granted again after every update.

If your keychain contains a code signing certificate named **“Schnipsel”**, `build.sh` uses it automatically. macOS then ties the permission to the bundle ID and certificate, so it survives updates – for everyone using your builds. Always sign releases with the same certificate.

## Project structure

| Path | Contents |
| --- | --- |
| `Sources/SchnipselCore` | History, search, pasteboard, storage, detection of codes, dates and invoices, statistics – no UI, with tests |
| `Sources/Schnipsel/App` | Launch, menu bar, global hotkey, preferences |
| `Sources/Schnipsel/Panel` | The history panel: keyboard, pasting, text cursor, paste stack |
| `Sources/Schnipsel/Clipboard` | Watching the pasteboard, in-memory history and usage |
| `Sources/Schnipsel/Screenshots` | Finding screenshots and analyzing them in the background |
| `Sources/Schnipsel/Services` | Apple Intelligence, Touch ID, Keychain, image tools, iPhone camera |
| `Sources/Schnipsel/Views` | SwiftUI interface, organized by window |
| `Sources/Schnipsel/Support` | Localization helpers; `--snapshot <folder>` renders the images on this page with sample data |
| `Tests` | Tests for the core (Swift Testing) |
| `Tools` | Icon, setup guide and DMG background, drawn at build time; demo GIF and social preview; translation check |
| `Resources` | `Info.plist`, translations and the DMG window layout |
| `docs` | Images for this page |

The code is written in the Swift 6 language mode with complete concurrency checking. Code comments are in German.

## License

Schnipsel is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE.md).

- **Allowed:** reading the code, building it yourself, modifying it, and using and sharing it for noncommercial purposes – personal use, hobby projects, schools, universities and charitable organizations.
- **Not allowed:** selling Schnipsel or works based on it, or using it commercially.
- If you pass it on, include the license and this notice:

```
Required Notice: Copyright 2026 Benjamin Bickhoff
```

This makes Schnipsel “source-available”, but not open source in the OSI sense.

## Contributing

Bug reports, ideas and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Please report security issues privately, see [SECURITY.md](SECURITY.md).
