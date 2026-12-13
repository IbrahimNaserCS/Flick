import Foundation
import ImageIO

enum ImageLoader {
    static let previewSize = 2300
    static let inspectionSize = 8192

    static func thumbnail(_ shot: Shot, size: Int) -> CGImage? {
        guard Shot(shot.url)?.id == shot.id, let src = CGImageSourceCreateWithURL(shot.url as CFURL, nil)
        else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(
            src, 0,
            [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: size,
            ] as CFDictionary)
    }
}

/// Bound CPU and memory usage while the user moves quickly through a stack.
@MainActor final class PreviewLoader {
    static let capacity = 6
    private let pool = OperationQueue()
    private var loading = Set<Shot.ID>()
    private let decode: @Sendable (Shot) -> CGImage?

    init(
        decode: @escaping @Sendable (Shot) -> CGImage? = {
            ImageLoader.thumbnail($0, size: ImageLoader.previewSize)
        }
    ) {
        self.decode = decode
        pool.maxConcurrentOperationCount = 3
    }

    func load(_ shot: Shot, completion: @escaping @MainActor @Sendable (CGImage?) -> Void) {
        guard loading.insert(shot.id).inserted else { return }
        pool.addOperation { [weak self, decode] in
            let image = decode(shot)
            Task { @MainActor in
                self?.loading.remove(shot.id)
                completion(image)
            }
        }
    }
}
