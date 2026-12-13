import Testing

@testable import Flick

struct SessionTests {
    let fixture: Fixtures
    let history = MemoryHistory()
    let files = FakeTrash()
    var session = ReviewSession()
    let card: Shot

    init() throws {
        fixture = try Fixtures()
        card = try fixture.image()
        session.replace(with: [card], mode: .confirmed, kept: [])
    }

    @Test mutating func failedKeepPreservesCard() {
        history.failWrites = true
        #expect(throws: Problem.self) { try session.decide(.keep, history: history, files: files) }
        #expect(session.current == card)
        #expect(session.log.isEmpty)
    }

    @Test mutating func failedMoveDoesNotRecordDeletion() {
        files.reject = true
        #expect(throws: Problem.self) { try session.decide(.trash, history: history, files: files) }
        #expect(session.current == card)
        #expect(history.choices.isEmpty)
    }

    @Test mutating func historyFailureAfterMovePreservesUndo() throws {
        history.failWrites = true
        let warning = try session.decide(.trash, history: history, files: files)
        #expect(warning != nil)
        #expect(session.deletedBytes == card.bytes)
        #expect(throws: Problem.self) { try session.undo(history: history, files: files) }
        history.failWrites = false
        let restored = try session.undo(history: history, files: files)
        #expect(restored?.choice == .trash)
        #expect(files.restores == 1)
        #expect(session.current == card)
        #expect(session.log.isEmpty)
    }

    @Test mutating func sequentialUndoAcrossStacks() throws {
        let second = try fixture.image("IMG_2025.png")
        session.replace(with: [second], mode: .possible, kept: [])
        _ = try session.decide(.keep, history: history, files: files)
        session.replace(with: [card], mode: .confirmed, kept: history.kept())
        _ = try session.decide(.trash, history: history, files: files)
        _ = try session.undo(history: history, files: files)
        #expect(session.current == card)
        _ = try session.undo(history: history, files: files)
        #expect(session.current == second)
        #expect(session.mode == .possible)
        #expect(history.kept().isEmpty)
        session.skip()
        #expect(session.skipped == 1)
        #expect(session.log.isEmpty)
    }

    @Test mutating func undoInKeptStackRestoresPreviousKeep() throws {
        session.replace(with: [card], mode: .kept, kept: [card.id])
        _ = try session.decide(.trash, history: history, files: files)
        _ = try session.undo(history: history, files: files)
        #expect(history.kept() == [card.id])
        #expect(session.kept == history.kept())
    }
}
