import Foundation
import SQLite3
import ImageIO
import Darwin

struct Shot: Identifiable, Equatable {
    let url: URL
    var reason: String?
    let id: String
    let date: Date
    let bytes: Int64
    static let formats = Set(["png","jpg","jpeg","heic","heif","tif","tiff","webp","gif","bmp","avif","jp2"])
    init?(_ url: URL) {
        guard Self.formats.contains(url.pathExtension.lowercased()),
              let v = try? url.resourceValues(forKeys: [.volumeIsLocalKey,.volumeUUIDStringKey,.ubiquitousItemDownloadingStatusKey,.isRegularFileKey]),
              v.volumeIsLocal == true, v.isRegularFile == true,
              v.ubiquitousItemDownloadingStatus != .notDownloaded else { return nil }
        var s = stat()
        guard lstat(url.path, &s) == 0, s.st_mode & S_IFMT == S_IFREG,
              s.st_flags & 0x40000000 == 0 else { return nil } // SF_DATALESS
        self.url = url
        bytes = s.st_size
        let born = s.st_birthtimespec
        date = Date(timeIntervalSince1970: Double(born.tv_sec))
        id = "\(v.volumeUUIDString ?? String(s.st_dev))/\(s.st_ino)/\(born.tv_sec).\(born.tv_nsec)/\(s.st_mtimespec.tv_sec).\(s.st_mtimespec.tv_nsec)/\(s.st_size)"
    }
    func thumbnail(_ size: Int) -> CGImage? {
        guard Shot(url)?.id == id, let src = CGImageSourceCreateWithURL(url as CFURL,nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(src,0,[
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceShouldCacheImmediately:true,
            kCGImageSourceThumbnailMaxPixelSize:size
        ] as CFDictionary)
    }
    func trash() throws -> URL {
        guard Shot(url)?.id == id else { throw Problem("The file has changed or moved. Refresh before deciding.") }
        var dest: NSURL?
        try FileManager.default.trashItem(at:url,resultingItemURL:&dest)
        guard let dest else { throw Problem("Check Trash in Finder. macOS did not return a restore location.") }
        return dest as URL
    }
    func restore(from source: URL) throws {
        guard Shot(source)?.id == id else { throw Problem("The item in Trash changed or is unavailable. Check Finder.") }
        try FileManager.default.moveItem(at:source,to:url)
    }
}
struct Problem: LocalizedError {
    var errorDescription: String?
    init(_ text:String) { errorDescription = text }
}

final class History {
    private var db: OpaquePointer?
    init(_ directory:URL) throws {
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        guard sqlite3_open(directory.appendingPathComponent("history.sqlite").path,&db) == SQLITE_OK else { throw failure }
        sqlite3_busy_timeout(db,1500)
        try query("CREATE TABLE IF NOT EXISTS reviews (id TEXT PRIMARY KEY, path TEXT, reviewed REAL, decision TEXT)")
    }
    deinit { sqlite3_close(db) }
    private var failure: Problem { Problem("History error — " + String(cString:sqlite3_errmsg(db))) }
    private func query(_ sql:String,_ values:[String] = [], row: (OpaquePointer)->Void = {_ in}) throws {
        var p: OpaquePointer?
        guard sqlite3_prepare_v2(db,sql,-1,&p,nil) == SQLITE_OK, let p else { throw failure }
        defer { sqlite3_finalize(p) }
        for (i,v) in values.enumerated() {
            guard sqlite3_bind_text(p,Int32(i+1),v,-1,unsafeBitCast(-1,to:sqlite3_destructor_type.self)) == SQLITE_OK else { throw failure }
        }
        while true {
            switch sqlite3_step(p) {
            case SQLITE_ROW: row(p)
            case SQLITE_DONE: return
            default: throw failure
            }
        }
    }
    func kept() throws -> Set<String> {
        var result = Set<String>()
        try query("SELECT id FROM reviews WHERE decision='keep'") { result.insert(String(cString:sqlite3_column_text($0,0))) }
        return result
    }
    func record(_ shot:Shot,_ keep:Bool?) throws {
        if let keep {
            try query("INSERT OR REPLACE INTO reviews VALUES(?,?,strftime('%s','now'),?)",[shot.id,shot.url.path,keep ? "keep":"trash"])
        } else { try query("DELETE FROM reviews WHERE id=?",[shot.id]) }
    }
    func reset() throws { try query("DELETE FROM reviews") }
}

enum Discovery {
    static func matches(_ url:URL) -> Bool {
        let name = url.lastPathComponent.lowercased().filter { !" _-".contains($0) }
        if name.contains("screenshot") { return true }
        guard Shot.formats.contains(url.pathExtension.lowercased()) else { return false }
        // Read the small capture flag directly even when Spotlight has no record.
        var bytes = [UInt8](repeating:0,count:256)
        let count = getxattr(url.path,"com.apple.metadata:kMDItemIsScreenCapture",&bytes,bytes.count,0,XATTR_NOFOLLOW)
        guard count > 0,
              let value = try? PropertyListSerialization.propertyList(from:Data(bytes.prefix(count)),format:nil)
        else { return false }
        return value as? Bool == true
    }
    static func scan(folders:[String], automatic:Bool = true, deep:Bool = false, kept:Set<String> = [], includeKept:Bool = false, progress:Progress? = nil) -> ([Shot],Int) {
        let fm = FileManager.default
        var files = [String:Shot](), missed = Set<String>()
        var candidates = [String:Shot]()
        func add(_ url:URL, confirmed:Bool = true) {
            let path = url.path
            guard !path.hasPrefix("/System/"), !path.hasPrefix("/private/"), !path.hasPrefix("/Library/"),
                  !path.contains("/Library/Caches/"), !path.contains("/Library/Containers/"),
                  !url.pathComponents.contains(where:{ $0.hasPrefix(".") || ["app","photoslibrary","photolibrary","bundle","framework","backupdb"].contains(($0 as NSString).pathExtension.lowercased()) }),
                  fm.isReadableFile(atPath:path), let shot = Shot(url) else { return }
            if confirmed {
                files[shot.id] = shot
            } else if includeKept && kept.contains(shot.id) {
                var prior = shot
                prior.reason = "Previously kept · possible screenshot"
                candidates[shot.id] = prior
            } else if deep && !kept.contains(shot.id) {
                candidates[shot.id] = shot
            }
        }
        if automatic {
            let task = Process(), pipe = Pipe()
            task.executableURL = URL(fileURLWithPath:"/usr/bin/mdfind")
            task.arguments = ["-0","(kMDItemIsScreenCapture == 1) || (kMDItemFSName == '*screenshot*'cd) || (kMDItemFSName == '*screen shot*'cd) || (kMDItemFSName == '*screen_shot*'cd) || (kMDItemFSName == '*screen-shot*'cd)"]
            task.standardOutput = pipe
            do {
                try task.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                if task.terminationStatus != 0 { missed.insert("Spotlight") }
                for path in data.split(separator:0) {
                    add(URL(fileURLWithPath:String(decoding:path,as:UTF8.self)))
                }
            } catch { missed.insert("Spotlight") }
        }
        let defaults = automatic ? [fm.homeDirectoryForCurrentUser.path] : []
        for path in Set(defaults + folders) {
            let root = URL(fileURLWithPath:path)
            guard (try? root.resourceValues(forKeys:[.volumeIsLocalKey]).volumeIsLocal) == true,
                  let items = fm.enumerator(at:root,includingPropertiesForKeys:[.isDirectoryKey],options:[.skipsHiddenFiles,.skipsPackageDescendants],errorHandler:{ url,_ in missed.insert(url.path); return true }) else { missed.insert(path); continue }
            for case let url as URL in items {
                if ["node_modules","Library","System","DerivedData","Pods"].contains(url.lastPathComponent) { items.skipDescendants(); continue }
                if progress?.isCancelled == true { return ([],0) }
                guard Shot.formats.contains(url.pathExtension.lowercased()) else { continue }
                if matches(url) { add(url) }
                else if deep || includeKept { add(url,confirmed:false) }
            }
        }
        if deep || includeKept {
            let extra = candidates.values.filter { files[$0.id] == nil }
            progress?.totalUnitCount = Int64(extra.count)
            if deep { files.removeAll() }
            for var item in extra {
                if progress?.isCancelled == true { return ([],0) }
                if deep { item.reason = autoreleasepool { DeepScan.reason(for:item) } }
                if item.reason != nil { files[item.id] = item }
                progress?.completedUnitCount += 1
            }
        }
        return (Array(files.values),missed.count)
    }
}
