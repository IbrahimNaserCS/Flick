import Foundation
import Testing

@testable import Flick

struct DiscoveryTests {
    let scanner = ScreenshotScanner(home: nil, spotlight: { [] })

    @Test func namesAndCaptureTags() throws {
        let files = try Fixtures()
        let first = try files.image("Screen Shot 2025.png")
        let second = try files.image("another-SCREENSHOT.PNG")
        let third = try files.image("diagram.png")
        _ = try files.image("holiday.png")
        _ = try files.image(".hidden/Screenshot.png")
        _ = try files.image("Library/Screenshot.png")
        let flag = try PropertyListSerialization.data(fromPropertyList: true, format: .binary, options: 0)
        let status = flag.withUnsafeBytes {
            setxattr(
                third.url.path, "com.apple.metadata:kMDItemIsScreenCapture", $0.baseAddress, flag.count, 0, 0)
        }
        try #require(status == 0)
        let result = try scanner.scan(files.request())
        #expect(Set(result.shots.map(\.id)) == [first.id, second.id, third.id])
    }

    @Test func spotlightTakesPrecedenceAndDeduplicates() throws {
        let files = try Fixtures()
        let card = try files.image("IMG_2000.png")
        let indexed = ScreenshotScanner(home: nil, spotlight: { [card.url, card.url] })
        let confirmed = try indexed.scan(files.request())
        let possible = try indexed.scan(files.request(.possible))
        #expect(confirmed.shots == [card])
        #expect(possible.shots.isEmpty)
    }

    @Test func classificationAndKeptFiltering() throws {
        let files = try Fixtures()
        let project = try files.image("docs/screenshots/test.png")
        let numbered = try files.image("IMG_0421.png")
        let screen = try files.image("wide.png", width: 1280, height: 720)
        let confirmed = try files.image()
        let possible = try scanner.scan(files.request(.possible))
        #expect(Set(possible.shots.map(\.id)) == [project.id, numbered.id, screen.id])
        #expect(possible.shots.first { $0.id == project.id }?.reason?.contains("Project") == true)
        let known: Set<String> = [project.id, confirmed.id]
        let remaining = try scanner.scan(files.request(.possible, kept: known))
        #expect(remaining.shots.count == 2)
        let kept = try scanner.scan(files.request(.kept, kept: known))
        #expect(Set(kept.shots.map(\.id)) == known)
        let normal = try scanner.scan(files.request(kept: known))
        #expect(normal.shots.isEmpty)
    }

    @Test func cancellationDiscardsPartialResults() throws {
        let files = try Fixtures()
        _ = try files.image("other.png")
        let request = files.request(.possible)
        let cancelling = ScreenshotScanner(
            home: nil, spotlight: { [] },
            classify: { _ in
                request.progress.cancel()
                return "Candidate"
            })
        #expect(throws: CancellationError.self) { try cancelling.scan(request) }
    }

    @Test func spotlightFailureStillScansFolders() throws {
        let files = try Fixtures()
        let shot = try files.image()
        let partial = ScreenshotScanner(home: nil, spotlight: { throw Problem("Unavailable") })
        let result = try partial.scan(files.request())
        #expect(result.missed == 1)
        #expect(result.shots == [shot])
    }
}
