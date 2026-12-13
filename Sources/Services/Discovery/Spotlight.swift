import Foundation

enum Spotlight {
    static func matches() throws -> [URL] {
        let task = Process()
        let pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/mdfind")
        task.arguments = [
            "-0",
            "(kMDItemIsScreenCapture == 1) || (kMDItemFSName == '*screenshot*'cd) || (kMDItemFSName == '*screen shot*'cd) || (kMDItemFSName == '*screen_shot*'cd) || (kMDItemFSName == '*screen-shot*'cd)",
        ]

        task.standardOutput = pipe
        try task.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { throw Problem("Spotlight search failed.") }
        return data.split(separator: 0).map { URL(fileURLWithPath: String(decoding: $0, as: UTF8.self)) }
    }
}
