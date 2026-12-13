# Contributing to Flick

Start with the [architecture guide](Docs/Architecture.md) for a map of the code. To try a small change, edit a view in `Sources/Views` and run the test suite. A recent Swift 6 toolchain on macOS 14 or later is sufficient. The Command Line Tools include Swift Testing and the Swift formatter.

## Local development

Run commands from the repository root.

| Command | Result |
| --- | --- |
| `swift build` | Debug executable for the current Mac |
| `./build.sh test` | Swift Testing suite using synthetic images |
| `swift test --disable-xctest --filter SessionTests` | One suite, including failure and retry cases |
| `./build.sh format` | Format Swift files in place with the toolchain’s swift-format |
| `./build.sh lint` | Check formatting without changing files |
| `./build.sh` | Ad-hoc signed universal app in `build/Flick.app` |
| `./build.sh dmg` | Build the app, package it and verify `build/Flick.dmg` |
| `./build.sh art` | Regenerate the tracked icon, preview and GIF using synthetic examples |

Open `Package.swift` in Xcode for navigation and debugging. For a realistic launch, use `open build/Flick.app` so the bundle identifier, privacy descriptions and preferences match a normal installation. Launching the app searches your Mac. Use generated files for decisions you intend to test.

## Tests and privacy

The default suite uses Swift Testing. It creates unique fixture directories under `build/`, isolated SQLite databases and temporary preferences. The command disables XCTest so it also works on Macs with only Command Line Tools. The scanner excludes hidden and system paths. Use a visible checkout under your home directory for discovery tests.

The real Trash test is opt-in. Run `FLICK_TEST_TRASH=1 ./build.sh test` on a local Mac. It moves a generated PNG, places a different file at the same path, verifies restore refuses to overwrite it, then retries. Other tests use in-memory doubles for filesystem mutations and history failures. Avoid running against personal screenshot folders or the real history database in tests.

## Before a pull request

1. Add a regression test for a bug or a focused example for a new rule.
2. Run `./build.sh format`, `./build.sh lint`, `./build.sh test` and `git diff --check`.
3. Review changes for personal paths, filenames, screenshots, preferences and database files. Use synthetic examples for UI changes.
4. Explain the behavior change and how you verified it. Call out effects on original files, history compatibility and undo.

[GitHub Actions](.github/workflows/ci.yml) runs formatting, tests and a universal build on macOS for pull requests and pushes to main. It has read-only repository access and does not publish releases.

## Release checks

- Update the short version and increment the bundle build number in `Info.plist`. Run the opt-in Trash test and `./build.sh dmg`.
- On a test account with disposable images, verify folder permissions, refresh, ordering, Deep Scan cancellation, skip and cross-stack undo. Check zoom, pan, file paths, keyboard shortcuts, sound and Reduce Motion.
- Quit and reopen to verify keeps persist. Reset only disposable history. Confirm reset leaves originals and Trash untouched.
- Check both architectures with `lipo build/Flick.app/Contents/MacOS/Flick -verify_arch arm64 x86_64`. Test each on compatible hardware when available.
- Generate a download checksum with `shasum -a 256 build/Flick.dmg`. Tag the tested commit and compare the published asset digest with the local checksum. The build script uses an ad-hoc signature. Disclose that the build lacks Apple notarization.
