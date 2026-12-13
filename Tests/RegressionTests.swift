import Foundation
import Testing

@testable import Flick

struct RegressionTests {
    /// Reconstruct the exact 1.2 key independently so an encoding change fails loudly.
    @Test func legacyFileIdentity() throws {
        let fixtures = try Fixtures()
        let shot = try fixtures.image()
        let volume = try shot.url.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString
        var info = stat()
        try #require(lstat(shot.url.path, &info) == 0)
        let birth = info.st_birthtimespec
        let modified = info.st_mtimespec
        let key = [
            volume ?? String(info.st_dev), String(info.st_ino),
            "\(birth.tv_sec).\(birth.tv_nsec)", "\(modified.tv_sec).\(modified.tv_nsec)",
            String(info.st_size),
        ].joined(separator: "/")
        #expect(shot.id == key)
    }

    @Test func classificationCannotPromoteAnOrdinarySmallImage() throws {
        let fixtures = try Fixtures()
        _ = try fixtures.image("holiday.png")
        let scanner = ScreenshotScanner(home: nil, spotlight: { [] })
        let result = try scanner.scan(fixtures.request(.possible))
        #expect(result.shots.isEmpty)
    }

    @Test func resetClearsPausedReviewsAndUndo() throws {
        let fixtures = try Fixtures()
        let shot = try fixtures.image()
        let history = MemoryHistory()
        let files = FakeTrash()
        var session = ReviewSession()
        session.replace(with: [shot], mode: .confirmed, kept: [])
        _ = try session.decide(.keep, history: history, files: files)
        session.replace(with: [shot], mode: .kept, kept: history.kept())
        try session.reset(history: history)
        #expect(session.mode == .confirmed)
        #expect(session.log.isEmpty)
        #expect(history.kept().isEmpty)
        #expect(Shot(shot.url) == shot)
    }

    @Test func largestFirstUsesTopOfStack() throws {
        let fixtures = try Fixtures()
        let large = try fixtures.image("large.png", width: 1920, height: 1080)
        let small = try fixtures.image("small.png")
        try #require(large.bytes > small.bytes)
        var session = ReviewSession()
        session.replace(with: [large, small], mode: .confirmed, kept: [])
        session.sort(.largest)
        #expect(session.current == large)
        session.skip()
        #expect(session.current == small)
    }
}
