<p align="center">
  <img src="docs/images/icon.png" width="112" alt="Fichero Štítky app icon">
</p>

<h1 align="center">Fichero Štítky</h1>

<p align="center">
  A native iOS app for the Fichero (AiYin D11s) Bluetooth label printer.<br>
  <b>What you see on screen is, dot for dot, what comes out on paper.</b>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-black" alt="iOS 17+">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-orange" alt="Swift, SwiftUI">
  <img src="https://img.shields.io/badge/dependencies-none-brightgreen" alt="No third-party dependencies">
</p>

<p align="center">
  <img src="docs/images/print.png" width="24%" alt="Label editor with a live preview">
  <img src="docs/images/queue.png" width="24%" alt="Queue of labels waiting to be printed">
  <img src="docs/images/history.png" width="24%" alt="History of printed labels">
  <img src="docs/images/settings.png" width="24%" alt="Print density, calibration and printer details">
</p>

## Why

I use the printer to make quick labels for sorting things. After an update, its official app got worse: the preview no longer matched the paper and print quality dropped. It was also cluttered with things I didn't need.

So I wrote my own. Open the app, type, tap print. The interface is in Czech; *štítky* means "labels".

## Features

- **Exact preview.** The preview is decoded from the same 1-bit bitmap that is sent to the printer, including calibration and the areas the print head can't reach.
- **Automatic layout.** Text grows to fill the label. Each line can also be sized and positioned by hand.
- **Print queue.** Prepare labels away from the printer and print them all later. A label leaves the queue only when the printer confirms it, or when you delete it.
- **History.** Tap any printed label to load it back into the editor.
- **iCloud sync.** The queue, history and label counter are stored with SwiftData and synced through CloudKit.
- **Printer status.** Clear messages for an open cover, no paper or overheating, plus battery level, auto power-off and a count of labels left on the roll.

## How it works

```text
LabelDoc ──► BlockLayout ──► 1-bit canvas ──► LabelBitmap ──┬──► packed raster ──► BLE ──► paper
 (text)      (auto-fit)      (240 × 96 dots)  (rotated,     │
                                               calibrated)  └──► inverse transform ──► preview
```

**One bitmap, two outputs.** The preview is never drawn separately. `LabelBitmap.toCanvas` reverses the rotation and calibration applied by `fromCanvas`, so anything clipped on paper is clipped on screen too.

**Printer protocol.** The app talks to the printer directly over CoreBluetooth. It checks the printer's status, streams the raster in small chunks with flow control, and waits for confirmation. I started from the community [protocol documentation](https://github.com/0xMH/fichero-printer), verified it on real hardware, and measured the feed and head offsets with test prints.

**A fake printer.** The iOS Simulator has no Bluetooth, so debug builds include a simulated printer that answers the real byte commands. It can run out of paper, overheat, stop replying or disconnect in the middle of a print. The tests use it too.

| Folder | Contents |
|---|---|
| `Stitky/Core` | Label model, layout, rendering, printer commands, print job |
| `Stitky/BLE` | CoreBluetooth transport, connection rules, printer session |
| `Stitky/Queue`, `History`, `Counter` | SwiftData models and their logic |
| `Stitky/Fake` | Simulated printer (debug builds only) |
| `Stitky/UI` | SwiftUI screens |
| `StitkyTests` | 231 unit tests |

## Try it without a printer

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen generate
open Stitky.xcodeproj
```

In the scheme's **Run → Arguments**, add `-fakePrinter on` and run the app in a simulator. To start with a problem, use a value such as `"nopaper=1&battery=15"`. You can also change the state while the app is running:

```sh
xcrun simctl openurl booted "stitky://fake?cover=1"
```

All parameters are listed in [docs/DEBUGGING.md](docs/DEBUGGING.md) (in Czech).

To run the app on your own iPhone, change the development team, bundle identifier and iCloud container in `project.yml`, and the container name in `HistoryContainer.swift`.

## Compatibility

Tested with one printer: a Fichero sold as model D11s, firmware 2.4.9, with 30 × 14 mm labels. Niimbot D11 and D110 printers have similar names but use a different protocol and are not supported.

## How it was built

I built the app with [Claude Code](https://claude.com/claude-code). Larger features started as a written specification with given-when-then scenarios, followed by a plan, tests and code. The specifications and plans are in [`docs/superpowers`](docs/superpowers) (in Czech).

## Credits

- [0xMH/fichero-printer](https://github.com/0xMH/fichero-printer) for documenting the printer protocol.

This is an unofficial personal project. It is not affiliated with or endorsed by the maker of the Fichero printer.
