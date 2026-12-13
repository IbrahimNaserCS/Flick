import SwiftUI
import AppKit

enum StackMode { case confirmed, possible, kept }
struct Decision {
    var mode:StackMode = .confirmed
    let shot:Shot
    let wasKept:Bool
    var trash:URL?
}
struct Flight:Identifiable {
    let id = UUID()
    let image:CGImage
    let keep:Bool
    let start:CGSize
}
@MainActor final class Review: ObservableObject {
    @Published var queue = [Shot]()
    @Published var images = [String:CGImage]()
    @Published var failed = Set<String>()
    @Published var flights = [Flight]()
    @Published var log = [Decision]()
    @Published var busy = false
    @Published var error:String?
    @Published var zoom = false
    @Published var mode:StackMode = .confirmed
    @Published var scanningDeep = false
    @Published var progress = Progress(totalUnitCount:-1)
    var keptMode:Bool { mode == .kept }
    var deep:Bool { mode == .possible }
    private var paused:[StackMode:[Shot]] = [:]
    @Published var missed = 0
    @Published var skipped = 0
    @Published var folders = UserDefaults.standard.stringArray(forKey:"folders") ?? [] {
        didSet { UserDefaults.standard.set(folders,forKey:"folders") }
    }
    @Published var sort = UserDefaults.standard.integer(forKey:"sort") {
        didSet { UserDefaults.standard.set(sort,forKey:"sort"); order() }
    }
    @Published var sound = UserDefaults.standard.bool(forKey:"sound") {
        didSet { UserDefaults.standard.set(sound,forKey:"sound") }
    }
    @Published var returning = UUID()
    var undoSide:CGFloat = 1
    private var pendingReturn:String?
    var history:History?
    var kept = Set<String>()
    private var loading = Set<String>()
    private let pool:OperationQueue = { let p = OperationQueue(); p.maxConcurrentOperationCount = 3; return p }()
    var current:Shot? { queue.last }
    var image:CGImage? { current.flatMap { images[$0.id] } }
    var deleted:Int { log.filter { $0.trash != nil }.count }
    var storage:String { size(log.reduce(0) { $0 + ($1.trash == nil ? 0 : $1.shot.bytes) }) }
    func size(_ bytes:Int64)->String { bytes == 0 ? "0 KB" : ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file) }
    func order() {
        switch sort {
        case 1: queue.sort { $0.date < $1.date }
        case 2: queue.sort { $0.bytes < $1.bytes }
        case 3: queue.shuffle()
        default: queue.sort { $0.date > $1.date }
        }
        preload()
    }
    func scan(_ target:StackMode = .confirmed) {
        guard !busy else { return }
        do {
            if history == nil {
                history = try History(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Flick"))
            }
            kept = try history!.kept()
        } catch { self.error = error.localizedDescription; return }
        busy = true; zoom = false; scanningDeep = target == .possible
        let token = Progress(totalUnitCount:-1)
        progress = token
        let known = kept
        let paths = folders
        DispatchQueue.global(qos:.userInitiated).async {
            let (found, count) = Discovery.scan(folders:paths,deep:target == .possible,kept:known,includeKept:target == .kept,progress:token)
            DispatchQueue.main.async {
                guard !token.isCancelled else { self.busy = false; return }
                if self.mode != target { self.paused[self.mode] = self.queue }
                self.mode = target
                self.skipped = 0
                self.failed.removeAll()
                self.missed = count
                self.queue = found.filter { self.kept.contains($0.id) == (target == .kept) }
                self.order()
                self.busy = false
            }
        }
    }
    func preload() {
        let next = queue.suffix(6)
        let ids = Set(next.map(\.id))
        images = images.filter { ids.contains($0.key) }
        for shot in next.reversed() where images[shot.id] == nil && !loading.contains(shot.id) && !failed.contains(shot.id) {
            loading.insert(shot.id)
            pool.addOperation {
                let preview = shot.thumbnail(2300)
                DispatchQueue.main.async {
                    self.loading.remove(shot.id)
                    guard self.queue.suffix(6).contains(shot) else { return }
                    if let preview {
                        self.images[shot.id] = preview
                        if self.pendingReturn == shot.id && self.current == shot {
                            self.returning = UUID()
                            self.pendingReturn = nil
                        }
                    } else { self.failed.insert(shot.id) }
                }
            }
        }
    }
    func decide(_ keep:Bool, start:CGSize = .zero) {
        guard !busy, !zoom, let shot = current, let image, let history else { return }
        var action = Decision(mode:mode,shot:shot,wasKept:kept.contains(shot.id))
        do {
            guard Shot(shot.url)?.id == shot.id else { throw Problem("This file changed. Refresh the stack to continue.") }
            if !keep { action.trash = try shot.trash() }
            try history.record(shot,keep)
        } catch {
            self.error = error.localizedDescription
            if action.trash == nil { return }
        }
        if keep { kept.insert(shot.id) } else { kept.remove(shot.id) }
        log.append(action)
        let flight = Flight(image:image,keep:keep,start:start)
        flights.append(flight)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.44) { self.flights.removeAll { $0.id == flight.id } }
        queue.removeLast()
        preload()
        play(keep ? "Tink":"Pop")
    }
    func skip() {
        guard !busy, !zoom, current != nil else { return }
        queue.removeLast()
        skipped += 1
        preload()
    }
    func undo() {
        guard !busy, !zoom, let action = log.last, let history else { return }
        do {
            let shot = action.shot
            if let source = action.trash {
                try shot.restore(from:source)
                log[log.count-1].trash = nil
            }
            try history.record(shot,action.wasKept ? true:nil)
            if action.wasKept { kept.insert(shot.id) } else { kept.remove(shot.id) }
            log.removeLast()
            if mode != action.mode {
                paused[mode] = queue
                mode = action.mode
                queue = paused.removeValue(forKey:mode) ?? []
            }
            queue.removeAll { $0.id == shot.id }
            undoSide = action.trash == nil ? 1 : -1
            pendingReturn = shot.id
            if images[shot.id] != nil { returning = UUID(); pendingReturn = nil }
            queue.append(shot)
            failed.remove(shot.id)
            preload()
            play("Morse")
        } catch { self.error = error.localizedDescription }
    }
    func play(_ name:String) {
        if sound, let effect = NSSound(named:name) { effect.volume = 0.18; effect.play() }
    }
    func reset() {
        do { try history?.reset(); log.removeAll(); paused.removeAll(); scan() }
        catch { self.error = error.localizedDescription }
    }
}
