import SwiftUI

struct KeyButton: View {
    let label: String, key: String, symbol: String, tint: Color
    let action: () -> Void
    @State var hover = false
    @Environment(\.isEnabled) var enabled
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                Text(label).fontWeight(.medium)
                Text(key).font(.system(size: 11, weight: .semibold, design: .rounded))
                    .frame(width: 21, height: 20).background(.white, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(.black.opacity(0.13)))
            }.padding(.horizontal, 15).frame(height: 42)
                .foregroundStyle(hover && enabled ? tint : Color.primary)
                .background(hover && enabled ? tint.opacity(0.09) : Color(white: 0.965), in: Capsule())
        }.buttonStyle(.plain).onHover { hover = $0 }.opacity(enabled ? 1 : 0.38)
    }
}

struct ScanButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(Color(white: configuration.isPressed ? 0.85 : 0.95), in: Capsule())
    }
}

struct DeepScanButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) { Label("Deep Scan", systemImage: "magnifyingglass").foregroundStyle(.blue) }
            .help("Review possible screenshots separately. May include photos and project files.")
    }
}
