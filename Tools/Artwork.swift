import SwiftUI
import UniformTypeIdentifiers

struct Sunset: View {
    var night = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            ZStack {
                LinearGradient(
                    colors: night
                        ? [Color.indigo, .cyan] : [Color(red: 1, green: 0.34, blue: 0.22), .orange, .yellow],
                    startPoint: .top, endPoint: .bottom)
                Circle().fill(.white.opacity(0.92)).frame(width: h * 0.33).position(x: w * 0.68, y: h * 0.37)
                ForEach(0..<3, id: \.self) { i in
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: h))
                        for n in 0...160 {
                            let x = Double(n) / 160
                            let y =
                                0.51 + Double(i) * 0.14 + sin(x * 5 + Double(i) * 2) * 0.12 + cos(
                                    x * 11 + Double(i)) * 0.028
                            p.addLine(to: CGPoint(x: w * x, y: h * y))
                        }
                        p.addLine(to: CGPoint(x: w, y: h))
                    }.fill(
                        (night
                            ? [Color.blue, .indigo, Color(red: 0.07, green: 0.11, blue: 0.26)]
                            : [
                                Color(red: 1, green: 0.47, blue: 0.25),
                                Color(red: 0.91, green: 0.18, blue: 0.22),
                                Color(red: 0.48, green: 0.08, blue: 0.24),
                            ])[i])
                }
            }
        }
    }
}
struct Icon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 188, style: .continuous).fill(
                LinearGradient(
                    colors: [Color(white: 0.29), Color(white: 0.05)], startPoint: .topLeading,
                    endPoint: .bottomTrailing)
            ).frame(width: 824, height: 824).shadow(color: .black.opacity(0.24), radius: 14, y: 12)
            RoundedRectangle(cornerRadius: 42).fill(Color(white: 0.86)).frame(width: 500, height: 548)
                .rotationEffect(.degrees(-13)).offset(x: -43, y: -12)
            Sunset().frame(width: 428, height: 420).clipShape(RoundedRectangle(cornerRadius: 16)).padding(34)
                .padding(.bottom, 62).background(.white, in: RoundedRectangle(cornerRadius: 42)).shadow(
                    radius: 18, y: 10
                ).rotationEffect(.degrees(10)).offset(x: 47, y: 13)
        }.frame(width: 1024, height: 1024)
    }
}
struct Example: View {
    let index: Int
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ForEach([Color.red, .orange, .green], id: \.self) { c in Circle().fill(c).frame(width: 11) }
                Spacer()
                Text("Field Notes     /     Vol. 0\(index+1)").font(.system(size: 14, design: .monospaced))
                Spacer()
                Image(systemName: "sidebar.right")
            }.padding(.horizontal, 22).frame(height: 46).background(Color(white: 0.95))
            Sunset(night: index % 2 == 1).overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("THE   LANDSCAPE   SERIES").font(
                        .system(size: 13, weight: .bold, design: .monospaced))
                    Text(["Golden hour", "Blue ridge", "Afterglow"][index]).font(
                        .system(size: 78, weight: .medium, design: .serif))
                }.foregroundStyle(.white).padding(52)
            }
        }.frame(width: 1000, height: 610)
    }
}
@main @MainActor struct Artwork {
    static func render<V: View>(_ v: V, _ scale: CGFloat = 1) -> CGImage {
        let r = ImageRenderer(content: v.environment(\.colorScheme, .light))
        r.scale = scale
        return r.cgImage!
    }
    static func save(_ image: CGImage, _ path: String) throws {
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(
            to: URL(fileURLWithPath: path))
    }
    static func main() throws {
        _ = NSApplication.shared
        for n in [16, 32, 128, 256, 512] {
            for scale in 1...2 {
                try save(
                    render(Icon(), Double(n * scale) / 1024),
                    "build/Flick.iconset/icon_\(n)x\(n)\(scale==2 ? "@2x":"").png")
            }
        }
        var cards: [Shot] = []
        var images: [Shot.ID: CGImage] = [:]
        for i in 0..<3 {
            let url = URL(fileURLWithPath: "build/Screenshot-\(i).png")
            let image = render(Example(index: i))
            try save(image, url.path)
            let s = Shot(url)!
            cards.insert(s, at: 0)
            images[s.id] = image
        }
        var session = ReviewSession()
        session.replace(with: cards, mode: .confirmed, kept: [])
        let store = try SQLiteHistory(URL(fileURLWithPath: "build/artwork-db"))
        func frame() -> some View {
            ReviewBoard(model: ReviewViewModel(session: session, images: images)).frame(
                width: 940, height: 708)
        }
        try save(render(frame(), 2), "Media/Review.png")
        let gif = CGImageDestinationCreateWithURL(
            URL(fileURLWithPath: "Media/Flick.gif") as CFURL, UTType.gif.identifier as CFString, 24, nil)!
        CGImageDestinationSetProperties(
            gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for i in 0...1 {
            let shot = session.current!
            let image = images[shot.id]!
            _ = try session.decide(i == 0 ? .trash : .keep, history: store, files: ArtworkTrash())
            for j in 0..<12 {
                let t = pow(Double(j) / 11, 1.7) * (i == 0 ? -1 : 1)
                let v = frame().overlay {
                    Photo(image: image).frame(width: 796, height: 441).rotationEffect(.degrees(t * 19))
                        .offset(x: t * 1060, y: -18 - abs(t) * 85).opacity(1 - abs(t))
                }.clipped()
                CGImageDestinationAddImage(
                    gif, render(v, 0.85),
                    [
                        kCGImagePropertyGIFDictionary: [
                            kCGImagePropertyGIFDelayTime: j == 0 || j == 11 ? 0.85 : 0.04
                        ]
                    ] as CFDictionary)
            }
        }
        precondition(CGImageDestinationFinalize(gif))
    }
}

/// Render demo actions without moving any files.
private struct ArtworkTrash: TrashService {
    func validate(_ shot: Shot) {}
    func trash(_ shot: Shot) -> URL { shot.url }
    func restore(_ shot: Shot, from source: URL) {}
}
