import Foundation

/// Identity is also the SQLite primary key. Preserve this encoding across releases.
struct Shot: Identifiable, Equatable {
    let url: URL
    var reason: String?
    let id: String
    let date: Date
    let bytes: Int64
    static let formats = Set([
        "png", "jpg", "jpeg", "heic", "heif", "tif", "tiff", "webp", "gif", "bmp", "avif", "jp2",
    ])
    init?(_ url: URL) {
        guard Self.formats.contains(url.pathExtension.lowercased()),
            let v = try? url.resourceValues(forKeys: [
                .volumeIsLocalKey, .volumeUUIDStringKey, .ubiquitousItemDownloadingStatusKey,
                .isRegularFileKey,
            ]),
            v.volumeIsLocal == true, v.isRegularFile == true,
            v.ubiquitousItemDownloadingStatus != .notDownloaded
        else { return nil }
        var s = stat()
        guard lstat(url.path, &s) == 0, s.st_mode & S_IFMT == S_IFREG,
            s.st_flags & 0x4000_0000 == 0
        else { return nil }  // SF_DATALESS
        self.url = url
        bytes = s.st_size
        let born = s.st_birthtimespec
        date = Date(timeIntervalSince1970: Double(born.tv_sec))
        id =
            "\(v.volumeUUIDString ?? String(s.st_dev))/\(s.st_ino)/\(born.tv_sec).\(born.tv_nsec)/\(s.st_mtimespec.tv_sec).\(s.st_mtimespec.tv_nsec)/\(s.st_size)"
    }
}

struct Problem: LocalizedError {
    var errorDescription: String?
    init(_ text: String) { errorDescription = text }
}
