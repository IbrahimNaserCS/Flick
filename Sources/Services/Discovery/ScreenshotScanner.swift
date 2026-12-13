import Foundation

struct ScanRequest: Sendable {
    let mode: StackMode
    let folders: [String]
    let kept: Set<String>
    var progress = Progress(totalUnitCount: -1)
}

struct ScanResult: Sendable {
    let shots: [Shot]
    var missed = 0
}

protocol ScreenshotScanning: Sendable {
    func scan(_ request: ScanRequest) throws -> ScanResult
}

/// A missing home URL limits discovery to explicitly supplied folders.
struct ScreenshotScanner: ScreenshotScanning {
    var home: URL? = FileManager.default.homeDirectoryForCurrentUser
    var spotlight: @Sendable () throws -> [URL] = Spotlight.matches
    var classify: @Sendable (Shot) -> String? = DeepScan.reason

    static func matches(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased().filter { !" _-".contains($0) }
        if name.contains("screenshot") { return true }
        guard Shot.formats.contains(url.pathExtension.lowercased()) else { return false }
        // Read the small capture flag directly even when Spotlight has no record.
        var bytes = [UInt8](repeating: 0, count: 256)
        let count = getxattr(
            url.path, "com.apple.metadata:kMDItemIsScreenCapture", &bytes, bytes.count, 0, XATTR_NOFOLLOW)
        guard count > 0,
            let value = try? PropertyListSerialization.propertyList(
                from: Data(bytes.prefix(count)), format: nil)
        else { return false }
        return value as? Bool == true
    }

    func scan(_ request: ScanRequest) throws -> ScanResult {
        let progress = request.progress
        func checkCancellation() throws {
            if progress.isCancelled || Task.isCancelled { throw CancellationError() }
        }
        try checkCancellation()
        let fm = FileManager.default
        var files = [String: Shot]()
        var missed = Set<String>()
        var candidates = [String: Shot]()
        func add(_ url: URL, confirmed: Bool = true) {
            let path = url.path
            guard !path.hasPrefix("/System/"), !path.hasPrefix("/private/"), !path.hasPrefix("/Library/"),
                !path.contains("/Library/Caches/"), !path.contains("/Library/Containers/"),
                !url.pathComponents.contains(where: {
                    $0.hasPrefix(".")
                        || ["app", "photoslibrary", "photolibrary", "bundle", "framework", "backupdb"]
                            .contains(($0 as NSString).pathExtension.lowercased())
                }),
                fm.isReadableFile(atPath: path), let shot = Shot(url)
            else { return }
            if confirmed {
                files[shot.id] = shot
            } else if request.mode == .kept && request.kept.contains(shot.id) {
                var prior = shot
                prior.reason = "Previously kept · possible screenshot"
                candidates[shot.id] = prior
            } else if request.mode == .possible && !request.kept.contains(shot.id) {
                candidates[shot.id] = shot
            }
        }

        do {
            for url in try spotlight() {
                try checkCancellation()
                add(url)
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            missed.insert("Spotlight")
        }
        var roots = Set(request.folders)
        if let home { roots.insert(home.path) }
        for path in roots {
            let root = URL(fileURLWithPath: path)
            guard (try? root.resourceValues(forKeys: [.volumeIsLocalKey]).volumeIsLocal) == true,
                let items = fm.enumerator(
                    at: root, includingPropertiesForKeys: [.isDirectoryKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants],
                    errorHandler: { url, _ in
                        missed.insert(url.path)
                        return true
                    })
            else {
                missed.insert(path)
                continue
            }
            for case let url as URL in items {
                if ["node_modules", "Library", "System", "DerivedData", "Pods"].contains(
                    url.lastPathComponent)
                {
                    items.skipDescendants()
                    continue
                }
                try checkCancellation()
                guard Shot.formats.contains(url.pathExtension.lowercased()) else { continue }
                if Self.matches(url) {
                    add(url)
                } else if request.mode != .confirmed {
                    add(url, confirmed: false)
                }
            }
        }

        // Spotlight and the filesystem can report the same file in either order.
        // A confirmed match always takes precedence over a heuristic.
        try checkCancellation()
        let extra = candidates.values.filter { files[$0.id] == nil }
        switch request.mode {
        case .confirmed:
            return ScanResult(
                shots: files.values.filter { !request.kept.contains($0.id) }, missed: missed.count)
        case .kept:
            return ScanResult(
                shots: files.values.filter { request.kept.contains($0.id) } + extra, missed: missed.count)
        case .possible:
            progress.totalUnitCount = Int64(extra.count)
            var possible: [Shot] = []
            for var shot in extra {
                try checkCancellation()
                shot.reason = autoreleasepool { classify(shot) }
                if shot.reason != nil { possible.append(shot) }
                progress.completedUnitCount += 1
            }
            try checkCancellation()
            return ScanResult(shots: possible, missed: missed.count)
        }
    }
}
