import SwiftUI

@main struct Checks {
    @MainActor static func main() throws {
        let fm = FileManager.default
        let dir = URL(fileURLWithPath:fm.currentDirectoryPath).appendingPathComponent("build/fixtures-\(UUID())")
        let db = try History(dir)
        defer { try? fm.removeItem(at:dir) }
        let a = dir.appendingPathComponent("Screen Shot 2025.png")
        let b = dir.appendingPathComponent("another-SCREENSHOT.PNG")
        let ctx = CGContext(data:nil,width:80,height:80,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        let png = NSBitmapImageRep(cgImage:ctx.makeImage()!).representation(using:.png,properties:[:])!
        try png.write(to:a)
        try fm.copyItem(at:a,to:b)
        try png.write(to:dir.appendingPathComponent("holiday.png"))
        let found = Discovery.scan(folders:[dir.path],automatic:false).0
        precondition(found.count == 2)
        let renamedCapture = dir.appendingPathComponent("diagram.png")
        try png.write(to:renamedCapture)
        let flag = try PropertyListSerialization.data(fromPropertyList:true,format:.binary,options:0)
        let status = flag.withUnsafeBytes { setxattr(renamedCapture.path,"com.apple.metadata:kMDItemIsScreenCapture",$0.baseAddress,flag.count,0,0) }
        precondition(status == 0)
        let tagged = Discovery.scan(folders:[dir.path],automatic:false).0
        precondition(tagged.count == 3 && tagged.contains { $0.url == renamedCapture })
        let first = Shot(a)!, second = Shot(b)!
        precondition(first.id != second.id)
        let model = Review()
        model.history = db; model.queue = [second,first]
        model.images = [first.id:first.thumbnail(100)!,second.id:second.thumbnail(100)!]
        model.decide(true)
        let saved = try History(dir).kept()
        precondition(saved == [first.id])
        model.decide(false)
        if let error = model.error { throw Problem(error) }
        precondition(!fm.fileExists(atPath:b.path))
        try png.write(to:b)
        model.undo()
        precondition(model.error != nil && model.log.count == 2 && Shot(b)?.id != second.id)
        try fm.removeItem(at:b)
        model.error = nil
        model.undo()
        if let error = model.error { throw Problem(error) }
        precondition(model.current == second && Shot(b) == second)
        model.undo()
        let empty = try db.kept()
        precondition(model.queue == [second,first] && empty.isEmpty)
        let renamed = dir.appendingPathComponent("renamed.png")
        try fm.moveItem(at:a,to:renamed)
        precondition(Shot(renamed)?.id == first.id)
        try fm.setAttributes([.modificationDate:Date.distantPast],ofItemAtPath:renamed.path)
        precondition(Shot(renamed)?.id != first.id)
        try db.record(second,true)
        try db.reset()
        let after = try db.kept()
        precondition(after.isEmpty && Shot(b) == second)
        print("PASS — discovery, persistent keep, Trash, conflict, sequential undo, rename, edit and reset")
    }
}
