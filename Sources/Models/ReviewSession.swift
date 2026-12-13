import Foundation

enum StackMode: Sendable { case confirmed, possible, kept }

/// Raw values are stored in history.sqlite.
enum ReviewChoice: String { case keep, trash }

/// A completed move and a completed database write are separate events.
/// Keep the destination until restore succeeds, even if SQLite is unavailable.
struct Decision {
    let mode: StackMode
    let shot: Shot
    let choice: ReviewChoice
    let wasKept: Bool
    var destination: URL?
}

/// Owns card order, history transitions and session-wide undo. The last card is on top.
struct ReviewSession {
    private(set) var mode: StackMode = .confirmed
    private(set) var queue: [Shot] = []
    private(set) var kept: Set<String> = []
    private(set) var log: [Decision] = []
    private(set) var skipped = 0
    private var paused: [StackMode: [Shot]] = [:]

    var current: Shot? { queue.last }
    var deleted: Int { log.filter { $0.choice == .trash }.count }
    var deletedBytes: Int64 { log.reduce(0) { $0 + ($1.choice == .trash ? $1.shot.bytes : 0) } }

    mutating func replace(with shots: [Shot], mode target: StackMode, kept known: Set<String>) {
        if mode != target { paused[mode] = queue }
        paused[target] = nil
        mode = target
        kept = known
        skipped = 0
        queue = shots
    }

    mutating func sort(_ order: SortOrder) {
        switch order {
        case .oldest: queue.sort { $0.date > $1.date }
        case .newest: queue.sort { $0.date < $1.date }
        case .largest: queue.sort { $0.bytes < $1.bytes }
        case .random: queue.shuffle()
        }
    }

    mutating func skip() {
        if queue.popLast() != nil { skipped += 1 }
    }

    /// If the original has already moved, commit the undo entry and surface a warning.
    /// A failed keep or failed move leaves the stack untouched.
    mutating func decide(_ choice: ReviewChoice, history: any HistoryRepository, files: any TrashService)
        throws -> String?
    {
        guard let shot = current else { throw Problem("No card to review.") }
        var action = Decision(mode: mode, shot: shot, choice: choice, wasKept: kept.contains(shot.id))
        var warning: String?
        switch choice {
        case .keep:
            try files.validate(shot)
            try history.record(shot, .keep)
            kept.insert(shot.id)
        case .trash:
            action.destination = try files.trash(shot)
            do { try history.record(shot, .trash) } catch {
                warning = "Moved to Trash. Undo is available for this session. " + error.localizedDescription
            }
            kept.remove(shot.id)
        }
        log.append(action)
        queue.removeLast()
        return warning
    }

    /// A retry after a history error must not move the same file twice.
    mutating func undo(history: any HistoryRepository, files: any TrashService) throws -> Decision? {
        guard let action = log.last else { return nil }
        let shot = action.shot
        if let destination = action.destination {
            try files.restore(shot, from: destination)
            log[log.count - 1].destination = nil
        }
        try history.record(shot, action.wasKept ? .keep : nil)
        if action.wasKept { kept.insert(shot.id) } else { kept.remove(shot.id) }
        log.removeLast()
        if mode != action.mode {
            paused[mode] = queue
            mode = action.mode
            queue = paused.removeValue(forKey: mode) ?? []
        }
        queue.removeAll { $0.id == shot.id }
        queue.append(shot)
        return action
    }

    mutating func reset(history: any HistoryRepository) throws {
        try history.reset()
        self = ReviewSession()
    }
}
