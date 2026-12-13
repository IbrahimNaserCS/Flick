import Foundation

protocol TrashService {
    func validate(_ shot: Shot) throws
    func trash(_ shot: Shot) throws -> URL
    func restore(_ shot: Shot, from source: URL) throws
}

struct SystemTrash: TrashService {
    func validate(_ shot: Shot) throws {
        guard Shot(shot.url)?.id == shot.id else {
            throw Problem("The file has changed or moved. Refresh before deciding.")
        }
    }

    func trash(_ shot: Shot) throws -> URL {
        try validate(shot)
        var destination: NSURL?
        try FileManager.default.trashItem(at: shot.url, resultingItemURL: &destination)
        guard let destination else {
            throw Problem("Check Trash in Finder. macOS did not return a restore location.")
        }
        return destination as URL
    }

    func restore(_ shot: Shot, from source: URL) throws {
        guard Shot(source)?.id == shot.id else {
            throw Problem("The item in Trash changed or is unavailable. Check Finder.")
        }
        // moveItem refuses to overwrite an existing file at the original path.
        try FileManager.default.moveItem(at: source, to: shot.url)
    }
}
