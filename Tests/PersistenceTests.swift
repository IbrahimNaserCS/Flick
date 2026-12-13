import Foundation
import SQLite3
import Testing

@testable import Flick

struct PersistenceTests {
    @Test func renameEditAndCopy() throws {
        let files = try Fixtures()
        let shot = try files.image()
        let fm = FileManager.default
        let copy = files.root.appendingPathComponent("copy.png")
        try fm.copyItem(at: shot.url, to: copy)
        let duplicate = try #require(Shot(copy))
        #expect(duplicate.id != shot.id)
        let renamed = files.root.appendingPathComponent("renamed.png")
        try fm.moveItem(at: shot.url, to: renamed)
        #expect(Shot(renamed)?.id == shot.id)
        try fm.setAttributes([.modificationDate: Date.distantPast], ofItemAtPath: renamed.path)
        let edited = try #require(Shot(renamed))
        #expect(edited.id != shot.id)
    }

    @Test func opensLegacyDatabaseAndResetsWithoutMovingFiles() throws {
        let files = try Fixtures()
        let shot = try files.image()
        var db: OpaquePointer?
        let path = files.root.appendingPathComponent("history.sqlite").path
        try #require(sqlite3_open(path, &db) == SQLITE_OK)
        let sql = """
            CREATE TABLE reviews (id TEXT PRIMARY KEY, path TEXT, reviewed REAL, decision TEXT);
            INSERT INTO reviews VALUES ('legacy-id','example.png',100,'keep');
            """
        let result = sqlite3_exec(db, sql, nil, nil, nil)
        sqlite3_close(db)
        try #require(result == SQLITE_OK)
        let store = try SQLiteHistory(files.root)
        #expect(try store.kept() == ["legacy-id"])
        try store.record(shot, .keep)
        #expect(try SQLiteHistory(files.root).kept() == ["legacy-id", shot.id])
        try store.record(shot, .trash)
        #expect(try store.kept() == ["legacy-id"])
        try store.reset()
        #expect(try store.kept().isEmpty)
        #expect(Shot(shot.url) == shot)
    }

    @Test @MainActor func settingsRetainExistingKeys() throws {
        let name = "FlickTests-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(2, forKey: "sort")
        defaults.set(["example"], forKey: "folders")
        let settings = SettingsViewModel(defaults: defaults)
        #expect(settings.sort == .largest)
        #expect(settings.folders == ["example"])
        settings.sound = true
        #expect(SettingsViewModel(defaults: defaults).sound)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["FLICK_TEST_TRASH"] == "1"))
    func realTrashConflictAndRetry() throws {
        let files = try Fixtures()
        let shot = try files.image("Screenshot-\(UUID()).png")
        let trash = SystemTrash()
        let destination = try trash.trash(shot)
        defer {
            if Shot(destination)?.id == shot.id {
                try? FileManager.default.moveItem(
                    at: destination, to: files.root.appendingPathComponent("recovered.png"))
            }
        }
        try #require(!FileManager.default.fileExists(atPath: shot.url.path))
        let replacement = try files.image(shot.url.lastPathComponent)
        #expect(throws: (any Error).self) { try trash.restore(shot, from: destination) }
        try #require(Shot(shot.url) == replacement)
        try FileManager.default.removeItem(at: replacement.url)
        try trash.restore(shot, from: destination)
        #expect(Shot(shot.url) == shot)
    }
}
