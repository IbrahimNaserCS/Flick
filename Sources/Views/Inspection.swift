import SwiftUI

struct InspectionPosition: Equatable {
    static let maximum: CGFloat = 12
    var scale: CGFloat = 1
    var offset: CGSize = .zero

    func adjusted(
        to requested: CGFloat, around anchor: UnitPoint = .center,
        drag: CGSize = .zero, viewport: CGSize, image: CGSize
    ) -> Self {
        guard viewport.width > 0, viewport.height > 0 else { return Self() }
        let next = min(Self.maximum, max(1, requested))
        let fit = min(viewport.width / image.width, viewport.height / image.height)
        func axis(
            _ old: CGFloat, _ fraction: CGFloat, _ movement: CGFloat,
            _ length: CGFloat, _ pixels: CGFloat
        ) -> CGFloat {
            let focus = (fraction - 0.5) * length
            let moved = focus + (old - focus) * next / scale + movement
            let limit = max(0, (pixels * fit * next - length) / 2)
            return min(limit, max(-limit, moved))
        }
        return Self(
            scale: next,
            offset: CGSize(
                width: axis(offset.width, anchor.x, drag.width, viewport.width, image.width),
                height: axis(offset.height, anchor.y, drag.height, viewport.height, image.height)))
    }
}

struct Inspection: View {
    let shot: Shot
    let preview: CGImage
    let close: () -> Void
    @State private var detail: CGImage?
    @State private var position = InspectionPosition()
    @GestureState private var pinch: MagnifyGesture.Value?
    @GestureState private var drag = CGSize.zero

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 14) {
                let size = CGSize(width: geometry.size.width, height: max(1, geometry.size.height - 54))
                let pixels = CGSize(width: preview.width, height: preview.height)
                let shown = position.adjusted(
                    to: position.scale * (pinch?.magnification ?? 1),
                    around: pinch?.startAnchor ?? .center, drag: drag, viewport: size, image: pixels)
                ZStack {
                    Color.white
                    Image(decorative: detail ?? preview, scale: 1)
                        .resizable().interpolation(.high).scaledToFit()
                        .scaleEffect(shown.scale).offset(shown.offset)
                }
                .frame(width: size.width, height: size.height)
                .clipped().contentShape(Rectangle())
                .gesture(
                    MagnifyGesture().updating($pinch) { value, state, _ in state = value }
                        .onEnded { value in
                            position = position.adjusted(
                                to: position.scale * value.magnification,
                                around: value.startAnchor, viewport: size, image: pixels)
                        }
                )
                .gesture(
                    DragGesture().updating($drag) { value, state, _ in state = value.translation }
                        .onEnded { value in
                            position = position.adjusted(
                                to: position.scale, drag: value.translation, viewport: size, image: pixels)
                        }
                )
                .gesture(
                    SpatialTapGesture(count: 2).onEnded { tap in
                        let anchor = UnitPoint(
                            x: tap.location.x / size.width, y: tap.location.y / size.height)
                        position = position.adjusted(
                            to: position.scale > 1 ? 1 : 2.5, around: anchor, viewport: size, image: pixels)
                    }
                )
                .onChange(of: size) { _, newSize in
                    position = position.adjusted(to: position.scale, viewport: newSize, image: pixels)
                }
                .help("Pinch or double-click to zoom. Drag to pan.")
                controls(size, pixels, shown.scale)
            }
        }
        .padding(.horizontal, 16).padding(.top, 32).padding(.bottom, 14)
        .background(Color.white.ignoresSafeArea())
        .task(id: shot.id) {
            guard max(preview.width, preview.height) >= ImageLoader.previewSize else { return }
            let larger = await Task.detached(priority: .userInitiated) {
                ImageLoader.thumbnail(shot, size: ImageLoader.inspectionSize)
            }.value
            if !Task.isCancelled { detail = larger }
        }
    }

    private func controls(_ size: CGSize, _ pixels: CGSize, _ scale: CGFloat) -> some View {
        HStack(spacing: 18) {
            Button {
                position = position.adjusted(to: position.scale / 1.5, viewport: size, image: pixels)
            } label: {
                Image(systemName: "minus.magnifyingglass").frame(width: 28, height: 30)
            }
            .keyboardShortcut("-").disabled(scale <= 1).help("Zoom out (⌘−)")
            Text(String(format: "%.3g×", Double(scale))).monospacedDigit().frame(width: 52)
            Button {
                position = position.adjusted(to: position.scale * 1.5, viewport: size, image: pixels)
            } label: {
                Image(systemName: "plus.magnifyingglass").frame(width: 28, height: 30)
            }
            .keyboardShortcut("=").disabled(scale >= InspectionPosition.maximum).help("Zoom in (⌘=)")
            Divider().frame(height: 16)
            Button("Fit") { position = InspectionPosition() }.keyboardShortcut("0").help("Fit to window (⌘0)")
            Button("Close  Esc", action: close)
        }
        .buttonStyle(.plain).font(.system(size: 14, weight: .medium))
        .padding(.horizontal, 18).padding(.vertical, 5)
        .background(Color(white: 0.96), in: Capsule())
    }
}
