# How Flick works

Flick is one Swift package with an executable and a test target. The source directories group responsibilities within the executable. Types stay internal, and tests use `@testable import Flick`. Start with the path for the change you want to make.

| Change | Start here | Test here |
| --- | --- | --- |
| Shortcut | [KeyboardHandler](../Sources/App/KeyboardHandler.swift) | [ReviewFlowTests](../Tests/ReviewFlowTests.swift) |
| Review action or undo | [ReviewSession](../Sources/Models/ReviewSession.swift) | [SessionTests](../Tests/SessionTests.swift) |
| Search or detection | [ScreenshotScanner](../Sources/Services/Discovery/ScreenshotScanner.swift) and [DeepScan](../Sources/Services/Discovery/DeepScan.swift) | [DiscoveryTests](../Tests/DiscoveryTests.swift) |
| File identity, Trash or history | [Shot](../Sources/Models/Shot.swift), [SystemTrash](../Sources/Services/TrashService.swift), [SQLiteHistory](../Sources/Services/HistoryRepository.swift) | [PersistenceTests](../Tests/PersistenceTests.swift) |
| Preferences | [SettingsViewModel](../Sources/ViewModels/SettingsViewModel.swift) and [SettingsView](../Sources/Views/SettingsView.swift) | [PersistenceTests](../Tests/PersistenceTests.swift) |
| Card layout or zoom | [ReviewBoard](../Sources/Views/ReviewBoard.swift), [CardStack](../Sources/Views/CardStack.swift), [Inspection](../Sources/Views/Inspection.swift) | [InspectionTests](../Tests/InspectionTests.swift) and [ReviewFlowTests](../Tests/ReviewFlowTests.swift) |

## Trace a delete

1. [FlickApp](../Sources/App/FlickApp.swift) owns the window and creates the [review view model](../Sources/ViewModels/ReviewViewModel.swift). A key press, button or completed drag sends the same `decide(.trash)` action.
2. The main-actor view model checks for a visible preview, an open history store and an idle review screen. Inspection blocks decisions. The last element of the session queue is the current card.
3. The session asks the Trash service to verify the file identity and move the original via macOS Trash. It records the returned destination, stack and prior keep status for undo. A failed move leaves the card visible.
4. The session records the decision in SQLite. The filesystem and SQLite cannot commit together. If the move succeeded but the database write failed, the session retains the undo entry and returns a warning. A failed keep leaves the card in place.
5. The view model starts the outgoing animation, requests upcoming previews and plays optional feedback. Views observe changes and send actions. They never write review history directly.

## Undo and recovery

Undo is last-in, first-out across stacks. Switching stacks saves the pending queue. Undo restores the original stack, removes duplicate entries and puts the returned card on top. A keep made while reviewing an existing keep restores that prior decision on undo. Skip is temporary and creates no log entry.

A restore checks the file in Trash and refuses to overwrite another file. After a successful move the session clears the pending restore URL before writing history. If SQLite fails, retrying undo only retries the database step. The undo log lives in memory. Quitting or resetting history ends it. Finder remains the fallback when an item is still in Trash.

## Discovery and concurrency

The view model takes a snapshot of folder preferences and kept IDs before starting a background scan. Spotlight and directory enumeration can find the same file. The scanner deduplicates by identity and prioritizes confirmed matches. Confirmed and possible stacks exclude kept IDs. The kept stack includes eligible prior decisions without repeating visual analysis.

Deep Scan runs only on unconfirmed candidates. It checks naming, metadata and display dimensions before invoking Vision on a small local image. Cancellation is cooperative between files. An in-progress Spotlight query or Vision request may finish first. A cancelled scan leaves the active queue unchanged.

[PreviewLoader](../Sources/Services/ImageLoader.swift) uses a bounded operation queue for image decoding. The view model keeps previews for the next six cards and checks membership again before accepting a result. Inspection can request a larger decode. File moves and SQLite writes run synchronously on the main actor to serialize decisions. A slow volume can delay the next action. Keep that ordering if moving writes off the main actor.

## Compatibility

The SQLite file remains at `~/Library/Application Support/Flick/history.sqlite`. The reviews table stores `id`, `path`, `reviewed` and `decision`. The ID encodes volume, inode, birth time, modification time and size. A path change alone preserves identity. An edit or copy can make a file eligible again. Changing the ID serialization or the raw values `keep` and `trash` requires a migration plan and a legacy fixture.

Preferences use the bundle domain from `Info.plist` and the keys `folders`, `sort` and `sound`. Preserve existing integer values when adding a [sort order](../Sources/Models/SortOrder.swift).

## Example extension

To recognize a new capture tool, add a positive filename fixture and an unrelated negative fixture in DiscoveryTests. Add a narrowly scoped check to `DeepScan.reason(for:)` and return a short, user-facing reason. Assert that the example appears only in Possible and disappears after a keep. Use an injected classifier for deterministic scanner tests. Keep expensive checks after cheap filters.

For a new storage implementation, conform to `HistoryRepository` and supply the view model’s `openHistory` closure. [Fixtures](../Tests/Fixtures.swift) shows how to inject in-memory history and a fake Trash service. Keep the production defaults isolated from tests.
