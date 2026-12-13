import Foundation
import ImageIO
import Vision

enum DeepScan {
    // Strong naming clues can identify even a small crop. Other candidates
    // must pass the metadata and screen geometry or visual checks below.
    static func reason(for shot: Shot) -> String? {
        let url = shot.url
        let name = url.deletingPathExtension().lastPathComponent.lowercased()
        let folders = url.deletingLastPathComponent().pathComponents.map {
            $0.lowercased().filter { !" _-".contains($0) }
        }
        if folders.contains(where: {
            ["screenshots", "screenshot", "screencaptures", "cleanshot"].contains($0)
        }) {
            return folders.contains("docs")
                ? "Project documentation · screenshots folder" : "Screenshots folder"
        }
        if [
            "cleanshot", "shottr", "screen capture", "screencap", "snipaste", "bildschirmfoto",
            "captura de pantalla", "لقطة شاشة", "截屏", "スクリーンショット",
        ].contains(where: name.contains) {
            return "Capture-style filename"
        }
        guard
            let source = CGImageSourceCreateWithURL(
                url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
            let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = info[kCGImagePropertyPixelWidth] as? Int,
            let height = info[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let tiff = info[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let exif = info[kCGImagePropertyExifDictionary] as? [CFString: Any]
        guard tiff?[kCGImagePropertyTIFFModel] == nil, tiff?[kCGImagePropertyTIFFMake] == nil,
            exif?[kCGImagePropertyExifExposureTime] == nil, exif?[kCGImagePropertyExifLensModel] == nil
        else { return nil }
        let png = url.pathExtension.lowercased() == "png"
        if png && name.range(of: "^img[_-][0-9]+", options: .regularExpression) != nil {
            return "Numbered PNG · no camera details"
        }
        if name.range(
            of: #"20\d\d[-_]\d\d[-_]\d\d (at )?\d{1,2}[.:]\d\d[.:]\d\d"#, options: .regularExpression) != nil
        {
            return "Timestamped file · no camera details"
        }
        let long = max(width, height)
        let short = min(width, height)
        guard long >= 550, short >= 220, long <= 16000 else { return nil }
        let ratio = Double(long) / Double(short)
        let display = [16.0 / 9, 1.6, 19.5 / 9, 2.0, 4.0 / 3, 1.54].contains { abs($0 - ratio) < 0.014 }
        if png && display
            && [
                640, 720, 750, 768, 800, 828, 900, 960, 1024, 1080, 1125, 1170, 1179, 1200, 1242, 1284, 1290,
                1320, 1440, 1536, 1600, 1800, 2160,
            ].contains(short)
        {
            return "Display resolution · no camera details"
        }
        guard let image = ImageLoader.thumbnail(shot, size: 768) else { return nil }
        // Detect text regions on device. No recognized strings are retained.
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let lines = (request.results ?? []).filter { $0.confidence > 0.45 && $0.boundingBox.width > 0.025 }
        let aligned =
            Dictionary(grouping: lines) { Int($0.boundingBox.minX * 24) }.values.map(\.count).max() ?? 0
        if lines.count >= (png || display ? 5 : 10) && aligned >= 3 {
            return "Aligned text · no camera details"
        }
        return nil
    }
}
