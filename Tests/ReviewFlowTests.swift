import SwiftUI
import Testing

@testable import Flick

private struct SampleScanner: ScreenshotScanning {
    let card: Shot
    func scan(_ request: ScanRequest) throws -> ScanResult {
        if request.mode == .possible { throw CancellationError() }
        return ScanResult(shots: request.kept.contains(card.id) ? [] : [card])
    }
}

@MainActor struct ReviewFlowTests {
    let files: Fixtures
    let card: Shot
    let history = MemoryHistory()
    let model: ReviewViewModel

    init() throws {
        files = try Fixtures()
        card = try files.image()
        let suite = try #require(UserDefaults(suiteName: "FlickTests-\(UUID())"))
        model = ReviewViewModel(
            preferences: SettingsViewModel(defaults: suite),
            scanner: SampleScanner(card: card), files: FakeTrash(), openHistory: { [history] in history })
    }

    private func loadCard() async throws {
        await model.scan()?.value
        // Observe the actual asynchronous preview. Bound failure time for CI.
        let deadline = ContinuousClock.now.advanced(by: .seconds(4))
        while model.image == nil && model.failed.isEmpty && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(model.image != nil)
    }

    @Test func inspectionPreventsDecisionsAndReturnsToCard() async throws {
        try await loadCard()
        _ = KeyboardHandler.handle(" ", model: model)
        #expect(model.zoom)
        for key in ["d", "k", "u"] { _ = KeyboardHandler.handle(key, model: model) }
        model.skip()
        _ = KeyboardHandler.handle("\u{1b}", model: model)
        #expect(!model.zoom)
        #expect(model.current == card)
        #expect(model.session.log.isEmpty)
        #expect(history.choices.isEmpty)
        _ = KeyboardHandler.handle("k", model: model)
        #expect(history.kept() == [card.id])
        _ = KeyboardHandler.handle("u", model: model)
        #expect(model.current == card)
        #expect(history.kept().isEmpty)
    }

    @Test func cancelledScanPreservesCurrentStack() async throws {
        try await loadCard()
        await model.scan(.possible)?.value
        #expect(!model.busy)
        #expect(model.error == nil)
        #expect(model.mode == .confirmed)
        #expect(model.current == card)
    }

    @Test func reviewBoardRendersAtMinimumWindowSize() async throws {
        _ = NSApplication.shared
        try await loadCard()
        let view = ReviewBoard(model: model).frame(width: 620, height: 510)
        let rendered = try #require(ImageRenderer(content: view).cgImage)
        #expect(rendered.width == 620)
        #expect(rendered.height == 510)
    }
}
