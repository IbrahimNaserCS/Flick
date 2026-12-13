import SwiftUI

struct Flight: Identifiable {
    static let duration = 0.34
    let id = UUID()
    let image: CGImage
    let keep: Bool
    let start: CGSize
}

/// Bridges the synchronous session rules to asynchronous discovery and SwiftUI.
@MainActor final class ReviewViewModel: ObservableObject {
    @Published private(set) var session = ReviewSession()
    @Published private(set) var images = [Shot.ID: CGImage]()
    @Published private(set) var failed = Set<Shot.ID>()
    @Published private(set) var flights = [Flight]()
    @Published private(set) var busy = false
    @Published private(set) var scanningDeep = false
    @Published private(set) var progress = Progress(totalUnitCount: -1)
    @Published private(set) var missed = 0
    @Published private(set) var returning = UUID()
    @Published var error: String?
    @Published var zoom = false

    let preferences: SettingsViewModel
    private let scanner: any ScreenshotScanning
    private let files: any TrashService
    private let previews: PreviewLoader
    private let openHistory: () throws -> any HistoryRepository
    private var history: (any HistoryRepository)?
    private var pendingReturn: Shot.ID?
    private(set) var undoSide: CGFloat = 1

    init(
        session: ReviewSession = ReviewSession(),
        images: [Shot.ID: CGImage] = [:],
        preferences: SettingsViewModel = SettingsViewModel(),
        scanner: any ScreenshotScanning = ScreenshotScanner(),
        files: any TrashService = SystemTrash(),
        previews: PreviewLoader = PreviewLoader(),
        openHistory: @escaping () throws -> any HistoryRepository = {
            try SQLiteHistory(
                FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
                    "Library/Application Support/Flick"))
        }
    ) {
        self.session = session
        self.images = images
        self.preferences = preferences
        self.scanner = scanner
        self.files = files
        self.previews = previews
        self.openHistory = openHistory
    }

    var current: Shot? { session.current }
    var image: CGImage? { current.flatMap { images[$0.id] } }
    var mode: StackMode { session.mode }
    var deep: Bool { mode == .possible }
    var keptMode: Bool { mode == .kept }
    var storage: String { size(session.deletedBytes) }
    func size(_ bytes: Int64) -> String {
        bytes == 0 ? "0 KB" : ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    func order() {
        session.sort(preferences.sort)
        preload()
    }

    /// Return the task so tests can wait for completion without sleeps.
    @discardableResult
    func scan(_ target: StackMode = .confirmed) -> Task<Void, Never>? {
        guard !busy else { return nil }
        let known: Set<String>
        do {
            let repository = try history ?? openHistory()
            known = try repository.kept()
            history = repository
        } catch {
            self.error = error.localizedDescription
            return nil
        }
        busy = true
        zoom = false
        scanningDeep = target == .possible
        let request = ScanRequest(mode: target, folders: preferences.folders, kept: known)
        progress = request.progress
        return Task {
            defer { busy = false }
            do {
                let result = try await Task.detached(priority: .userInitiated) { [scanner] in
                    try scanner.scan(request)
                }.value
                guard !request.progress.isCancelled, !Task.isCancelled else { return }
                session.replace(with: result.shots, mode: target, kept: known)
                failed.removeAll()
                missed = result.missed
                order()
            } catch is CancellationError {
                // Keep the previous stack intact.
            } catch { self.error = error.localizedDescription }
        }
    }

    private func preload() {
        let next = session.queue.suffix(PreviewLoader.capacity)
        let ids = Set(next.map(\.id))
        images = images.filter { ids.contains($0.key) }
        for shot in next.reversed() where images[shot.id] == nil && !failed.contains(shot.id) {
            previews.load(shot) { [weak self] preview in
                guard let self,
                    self.session.queue.suffix(PreviewLoader.capacity).contains(where: { $0.id == shot.id })
                else { return }
                guard let preview else {
                    self.failed.insert(shot.id)
                    return
                }
                self.images[shot.id] = preview
                if self.pendingReturn == shot.id && self.current?.id == shot.id {
                    self.returning = UUID()
                    self.pendingReturn = nil
                }
            }
        }
    }

    func decide(_ choice: ReviewChoice, start: CGSize = .zero) {
        guard !busy, !zoom, let image, let history else { return }
        do { error = try session.decide(choice, history: history, files: files) } catch {
            self.error = error.localizedDescription
            return
        }
        let flight = Flight(image: image, keep: choice == .keep, start: start)
        flights.append(flight)
        Task {
            try? await Task.sleep(for: .seconds(Flight.duration + 0.1))
            flights.removeAll { $0.id == flight.id }
        }
        preload()
        play(choice == .keep ? .keep : .trash)
    }

    func skip() {
        guard !busy, !zoom else { return }
        session.skip()
        preload()
    }

    func undo() {
        guard !busy, !zoom, let history else { return }
        do {
            guard let action = try session.undo(history: history, files: files) else { return }
            undoSide = action.choice == .keep ? 1 : -1
            pendingReturn = action.shot.id
            if image != nil {
                returning = UUID()
                pendingReturn = nil
            }
            failed.remove(action.shot.id)
            preload()
            play(.undo)
        } catch { self.error = error.localizedDescription }
    }

    private func play(_ sound: Feedback) {
        if preferences.sound { sound.play() }
    }

    func reset() {
        guard !busy, let history else { return }
        do {
            try session.reset(history: history)
            scan()
        } catch { self.error = error.localizedDescription }
    }
}
