import Foundation
import SQLite3

protocol HistoryRepository {
    func kept() throws -> Set<String>
    func record(_ shot: Shot, _ decision: ReviewChoice?) throws
    func reset() throws
}

final class SQLiteHistory: HistoryRepository {
    private var db: OpaquePointer?
    init(_ directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard sqlite3_open(directory.appendingPathComponent("history.sqlite").path, &db) == SQLITE_OK else {
            throw failure
        }
        sqlite3_busy_timeout(db, 1500)
        try query(
            "CREATE TABLE IF NOT EXISTS reviews (id TEXT PRIMARY KEY, path TEXT, reviewed REAL, decision TEXT)"
        )
    }
    deinit { sqlite3_close(db) }
    private var failure: Problem { Problem("History error — " + String(cString: sqlite3_errmsg(db))) }
    private func query(_ sql: String, _ values: [String] = [], row: (OpaquePointer) -> Void = { _ in }) throws
    {
        var p: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &p, nil) == SQLITE_OK, let p else { throw failure }
        defer { sqlite3_finalize(p) }
        for (i, v) in values.enumerated() {
            guard
                sqlite3_bind_text(p, Int32(i + 1), v, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                    == SQLITE_OK
            else { throw failure }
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
        try query("SELECT id FROM reviews WHERE decision='keep'") {
            result.insert(String(cString: sqlite3_column_text($0, 0)))
        }
        return result
    }
    func record(_ shot: Shot, _ decision: ReviewChoice?) throws {
        if let decision {
            try query(
                "INSERT OR REPLACE INTO reviews (id,path,reviewed,decision) VALUES(?,?,strftime('%s','now'),?)",
                [shot.id, shot.url.path, decision.rawValue])
        } else {
            try query("DELETE FROM reviews WHERE id=?", [shot.id])
        }
    }
    func reset() throws { try query("DELETE FROM reviews") }
}
