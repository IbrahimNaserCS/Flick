# Flick

Review your Mac screenshots one card at a time. Press **D** to move a file to Trash, **K** to keep it, or **U** to bring the last card back.

**[Download Flick for Mac](https://github.com/IbrahimNaserCS/Flick/releases/latest/download/Flick.dmg)** · macOS 14 or later · Apple silicon and Intel · MIT

![Flick reviewing generated sample screenshots](Media/Flick.gif)

## Install

Open the disk image and drag Flick into Applications. This release is ad-hoc signed and has no Apple notarization. If macOS blocks launch, review the source and download origin before proceeding. If you trust the build, try opening Flick once, then use **System Settings → Privacy & Security → Open Anyway**. You can also build from source below.

Grant access to the folders you want reviewed. Flick runs locally, with no analytics, accounts or network service. It searches Spotlight for screenshot metadata and filenames, then checks your home folder and added folders for screenshot names and macOS capture tags directly (skipping Library, hidden folders, packages and common build dependencies). Use **Settings → Add folder** for locations Spotlight misses. Refresh to pick up new files.

Flick skips cloud placeholders, network volumes, hidden paths and Apple Photos libraries. Locally downloaded files in synced folders can appear. **Deleting a synced file can also remove it from other devices.** Filename matches can include ordinary images, so check each card. Click the filename below any card to view and copy its full path. Use the folder icon to reveal the file in Finder.

## Review

| Shortcut | Action |
| --- | --- |
| D or drag left | Immediately move the original file to macOS Trash |
| K or drag right | Leave the original untouched and remember the decision |
| U | Undo the most recent keep or deletion, repeatedly, until you quit or reset history |
| Space or click | Enlarge the current card |
| Pinch or double-click | Zoom around the pointer while inspecting |
| Drag while inspecting | Pan the enlarged screenshot |
| ⌘= or ⌘− | Zoom in or out, up to 12× the fitted view |
| ⌘0 | Fit the image to the window |
| Esc or Space | Close the enlarged view |
| ⌘R | Rescan |

Flick starts with the oldest files. Change the order, enable quiet sound effects or revisit kept screenshots from the gear menu. The counter tracks bytes moved to Trash during this session. Space becomes available when macOS removes those files from Trash. Leave Trash intact while you might want to undo. If another file occupies the original path, move that replacement before retrying undo.

## Deep Scan

Choose **Deep Scan** on the completion screen or in Settings. The normal stack uses screenshot names and macOS capture metadata. Deep Scan builds a separate **Possible** stack, skipping confirmed matches and previously kept files. It only runs when selected or refreshed in that mode. Cancel returns to your previous stack.

Each possible match shows a reason and filename. Flick checks screenshot folders, capture-style names, numbered PNGs, timestamps, display dimensions and camera metadata. Apple Vision looks for aligned text on local thumbnails. These are clues, and ordinary photos, documents and project assets can qualify. The analysis stays on your Mac. No recognized text is saved.

Use **Skip** to defer a card until the next scan without recording a decision. **K** remembers a keep. **D** still moves the original to Trash immediately, even inside a project or synced folder. Click the folder icon to check its location. **U** reverses decisions across stacks during this session while the original is recoverable. **Back** returns to confirmed screenshots.

## Local history

Flick stores file identity, size, timestamps, path and decision in `~/Library/Application Support/Flick/history.sqlite`. Previews stay in memory. Kept files remain recognized after a same-volume move or rename if they still match discovery criteria. Copies and edits with a new identity, size or modification time can reappear.

**Review kept screenshots** revisits those decisions. **Reset review history** clears decisions and session undo while leaving files and Trash alone. A restored file from Finder can appear again on the next scan.

## Development

Flick targets macOS 14 or later and uses Swift 6, SwiftUI, AppKit and SQLite. The package has no external dependencies. Install the Xcode Command Line Tools or full Xcode.

```sh
git clone https://github.com/IbrahimNaserCS/Flick.git
cd Flick
./build.sh test
./build.sh
open build/Flick.app
```

Opening the app starts normal discovery and uses your existing Flick history. The test suite uses isolated fixtures. For a quick development build, run `swift build` or open `Package.swift` in Xcode.

- [Contributing](CONTRIBUTING.md) covers setup, test commands, formatting and release checks.
- [Architecture](Docs/Architecture.md) traces a decision from keyboard input to Trash and SQLite, explains undo, and shows where to add detection rules.
