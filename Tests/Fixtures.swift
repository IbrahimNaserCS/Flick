import AppKit
import Testing

@testable import Flick

/// Isolated under the checkout because the production scanner excludes /private/tmp.
final class Fixtures {
    let root: URL
    init() throws {
        root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("build/test-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: root) }

    func image(_ name: String = "Screenshot.png", width: Int = 80, height: Int = 80) throws -> Shot {
        let url = root.appendingPathComponent(name)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        )
        let image = try #require(context.makeImage())
        let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        try png.write(to: url)
        return try #require(Shot(url))
    }
    func request(_ mode: StackMode = .confirmed, kept: Set<String> = []) -> ScanRequest {
        ScanRequest(mode: mode, folders: [root.path], kept: kept)
    }
}

final class MemoryHistory: HistoryRepository {
    var choices: [String: ReviewChoice] = [:]
    var failWrites = false
    func kept() -> Set<String> { Set(choices.filter { $0.value == .keep }.keys) }
    func record(_ shot: Shot, _ choice: ReviewChoice?) throws {
        if failWrites { throw Problem("Write failed") }
        choices[shot.id] = choice
    }
    func reset() { choices.removeAll() }
}

final class FakeTrash: TrashService {
    var reject = false
    var restores = 0
    func validate(_ shot: Shot) throws {
        if reject { throw Problem("File changed") }
    }
    func trash(_ shot: Shot) throws -> URL {
        try validate(shot)
        return shot.url
    }
    func restore(_ shot: Shot, from source: URL) throws { restores += 1 }
}
