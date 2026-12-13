import SwiftUI

struct CardStack: View {
    @ObservedObject var model: ReviewViewModel
    let shot: Shot
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var drag = CGSize.zero
    var body: some View {
        ZStack {
            if let image = model.image {
                ForEach(Array(model.session.queue.suffix(3)), id: \.id) { item in
                    let depth = Array(model.session.queue.suffix(3).reversed()).firstIndex(of: item) ?? 0
                    Photo(image: depth == 0 ? image : model.images[item.id] ?? image)
                        .rotationEffect(.degrees(depth == 0 ? drag.width / 28 : depth == 1 ? -3 : 4))
                        .scaleEffect(depth == 0 ? 1 : 0.98)
                        .offset(depth == 0 ? drag : CGSize(width: depth == 1 ? -11 : 14, height: 4))
                        .animation(reduce || drag != .zero ? nil : .spring(duration: 0.32), value: depth)
                        .transition(
                            reduce
                                ? .opacity
                                : .asymmetric(
                                    insertion: .offset(x: model.undoSide * 420, y: -60).combined(
                                        with: .opacity), removal: .identity))
                }
                if abs(drag.width) > 30 {
                    Text(drag.width > 0 ? "Keep" : "Delete").font(.title.bold()).foregroundStyle(.white)
                        .padding()
                        .background(drag.width > 0 ? Color.green : Color.red, in: Capsule()).allowsHitTesting(
                            false)
                }
            } else if model.failed.contains(shot.id) {
                VStack(spacing: 12) {
                    Text("Preview unavailable").font(.title2)
                    Text(shot.url.lastPathComponent)
                    Button("Skip for now") { model.skip() }
                }
            } else {
                ProgressView()
            }
        }.animation(reduce ? nil : .spring(duration: 0.34), value: model.returning)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 6).onChanged { drag = $0.translation }.onEnded {
                    if abs($0.translation.width) > 90 {
                        model.decide($0.translation.width > 0 ? .keep : .trash, start: $0.translation)
                        drag = .zero
                    } else {
                        withAnimation(.spring(duration: 0.3)) { drag = .zero }
                    }
                }
            ).onTapGesture { if model.image != nil { model.zoom = true } }
            .help("Drag left to delete or right to keep. Click or press Space to enlarge.")
    }
}
