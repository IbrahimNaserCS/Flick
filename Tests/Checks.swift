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
        let viewport = CGSize(width:800,height:600)
        let landscape = CGSize(width:1600,height:900)
        let start = InspectionPosition()
        let zoomed = start.adjusted(to:2,around:UnitPoint(x:0.75,y:0.5),viewport:viewport,image:landscape)
        precondition(zoomed.offset == CGSize(width:-200,height:0))
        let panned = zoomed.adjusted(to:2,drag:CGSize(width:900,height:-900),viewport:viewport,image:landscape)
        precondition(panned.offset == CGSize(width:400,height:-150))
        let narrow = panned.adjusted(to:2,viewport:CGSize(width:200,height:600),image:landscape)
        precondition(narrow.offset == CGSize(width:100,height:0))
        precondition(panned.adjusted(to:0.1,viewport:viewport,image:landscape) == start)
        precondition(start.adjusted(to:100,viewport:viewport,image:landscape).scale == 12)
        model.zoom = true
        model.decide(false)
        model.decide(true)
        model.skip()
        model.zoom = false
        precondition(model.current == first && model.log.isEmpty && Shot(a) == first)
        print("PASS — zoom focus, pan bounds, resize, fit, maximum zoom and review isolation")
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
        let docs = dir.appendingPathComponent("docs/screenshots")
        try fm.createDirectory(at:docs,withIntermediateDirectories:true)
        let project = docs.appendingPathComponent("diagram.png")
        let numbered = dir.appendingPathComponent("IMG_0421.png")
        try png.write(to:project)
        try png.write(to:numbered)
        let screen = dir.appendingPathComponent("wide.png")
        let wide = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:1280,pixelsHigh:720,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        try wide.representation(using:.png,properties:[:])!.write(to:screen)
        let normal = Discovery.scan(folders:[dir.path],automatic:false).0
        let possible = Discovery.scan(folders:[dir.path],automatic:false,deep:true).0
        precondition(Set(possible.map(\.url)) == [project,numbered,screen])
        precondition(Set(normal.map(\.id)).isDisjoint(with:possible.map(\.id)))
        let card = possible.first { $0.url == project }!
        precondition(card.reason?.contains("Project") == true)
        model.mode = .possible
        model.queue = possible.filter { $0.id != card.id } + [card]
        model.images[card.id] = card.thumbnail(100)
        model.decide(true)
        let remaining = Discovery.scan(folders:[dir.path],automatic:false,deep:true,kept:model.kept).0
        precondition(remaining.count == 2 && !remaining.contains(card))
        let prior = Discovery.scan(folders:[dir.path],automatic:false,kept:model.kept,includeKept:true).0
        precondition(prior.contains { $0.id == card.id })
        model.mode = .confirmed
        model.queue = [second]
        model.images[second.id] = second.thumbnail(100)
        model.decide(true)
        model.undo()
        precondition(model.current == second)
        model.undo()
        precondition(model.mode == .possible && model.current == card)
        model.images[card.id] = card.thumbnail(100)
        model.decide(false)
        precondition(!fm.fileExists(atPath:project.path))
        model.undo()
        precondition(model.current == card && Shot(project)?.id == card.id)
        model.skip()
        precondition(model.skipped == 1 && !model.kept.contains(card.id))
        let cancelled = Progress(totalUnitCount:-1)
        cancelled.cancel()
        precondition(Discovery.scan(folders:[dir.path],automatic:false,deep:true,progress:cancelled).0.isEmpty)
        print("PASS — separate stacks, reasons, history, cross-stack undo, possible file restoration, skip, cancellation")
        print("PASS — discovery, persistent keep, Trash, conflict, sequential undo, rename, edit and reset")
    }
}
