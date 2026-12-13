import SwiftUI

struct ReviewHeader: View {
    @ObservedObject var model: ReviewViewModel
    @Binding var settings: Bool
    @Binding var resetting: Bool
    var body: some View {
        ZStack {
            HStack {
                Image(systemName: "square.stack.3d.up.fill").font(.title3)
                Text("Flick").font(.system(size: 21, weight: .bold, design: .rounded))
                Spacer()
                if model.missed > 0 {
                    Button {
                        model.error =
                            "Flick couldn't read \(model.missed) locations or search sources. Check Files and Folders access in System Settings, then refresh."
                    } label: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                }
                if model.deep || model.keptMode {
                    Button("Back") { model.scan() }.font(.body).help("Return to confirmed screenshots")
                }
                Button {
                    model.scan(model.mode)
                } label: {
                    Image(systemName: "arrow.clockwise")
                }.help("Refresh (⌘R)").keyboardShortcut("r")
                Button {
                    settings.toggle()
                } label: {
                    Image(systemName: "gearshape")
                }.help("Settings").popover(isPresented: $settings) {
                    SettingsView(
                        model: model, preferences: model.preferences, settings: $settings,
                        resetting: $resetting)
                }
            }.buttonStyle(.plain).font(.system(size: 16)).disabled(model.busy)
            if !model.busy {
                VStack(spacing: 8) {
                    HStack(spacing: 7) {
                        Text(
                            "\(model.session.queue.count) "
                                + (model.deep ? "possible" : model.keptMode ? "kept" : "confirmed")
                        ).fontWeight(.semibold)
                        Text("·  \(model.storage) in Trash").foregroundStyle(.secondary)
                    }.monospacedDigit()
                    Capsule().fill(Color(white: 0.92)).frame(width: 176, height: 4)
                        .overlay(alignment: .leading) {
                            Capsule().fill(.black).frame(
                                width: 176 * CGFloat(model.session.log.count)
                                    / CGFloat(max(1, model.session.log.count + model.session.queue.count)))
                        }
                }
            }
        }.frame(height: 42)
    }
}
