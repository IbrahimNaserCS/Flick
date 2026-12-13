import SwiftUI

struct ReviewBoard: View {
    @ObservedObject var model: ReviewViewModel
    @State var settings = false
    @State var resetting = false
    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(spacing: 0) {
                ReviewHeader(model: model, settings: $settings, resetting: $resetting).padding(
                    .horizontal, 26
                ).padding(.top, 32)
                ZStack {
                    if model.busy {
                        VStack(spacing: 15) {
                            if model.scanningDeep {
                                Text("Looking for possible screenshots…").font(.headline)
                                ProgressView(model.progress).frame(width: 260)
                                Text("Analyzing local images on this Mac").foregroundStyle(.secondary)
                                Button("Cancel") { model.progress.cancel() }.keyboardShortcut(.cancelAction)
                            } else {
                                ProgressView()
                                Text("Finding screenshots…")
                            }
                        }
                    } else if let shot = model.current {
                        CardStack(model: model, shot: shot)
                    } else {
                        CompletionView(model: model)
                    }
                    GeometryReader { proxy in
                        ForEach(model.flights) { flight in
                            Flying(flight: flight, width: proxy.size.width + 120)
                                .frame(width: proxy.size.width, height: proxy.size.height)
                        }
                    }.allowsHitTesting(false)
                }.padding(.horizontal, 72).padding(.vertical, 46)
                if let shot = model.current, !model.busy {
                    if let reason = shot.reason {
                        HStack(spacing: 8) {
                            Image(systemName: "questionmark.circle.fill").foregroundStyle(.orange)
                            Text(verbatim: reason).font(.system(size: 13, weight: .medium)).foregroundStyle(
                                Color.black)
                            Button("Skip") { model.skip() }.buttonStyle(ScanButtonStyle())
                        }.padding(.bottom, 6)
                    }
                    HStack(spacing: 9) {
                        FileLocation(url: shot.url).id(shot.url).layoutPriority(-1)
                        Text("·")
                        Text(
                            verbatim: DateFormatter.localizedString(
                                from: shot.date, dateStyle: .long, timeStyle: .none))
                        Text("·")
                        Text(model.size(shot.bytes))
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([shot.url])
                        } label: {
                            Image(systemName: "folder")
                        }.buttonStyle(.plain).help("Show in Finder")
                    }.frame(maxWidth: 535).foregroundStyle(.secondary)
                }
                if !model.busy {
                    HStack(spacing: 16) {
                        KeyButton(label: "Delete", key: "D", symbol: "trash", tint: .red) {
                            model.decide(.trash)
                        }.disabled(model.image == nil)
                        KeyButton(label: "Undo", key: "U", symbol: "arrow.uturn.backward", tint: .blue) {
                            model.undo()
                        }.disabled(model.session.log.isEmpty)
                        KeyButton(label: "Keep", key: "K", symbol: "checkmark", tint: .green) {
                            model.decide(.keep)
                        }.disabled(model.image == nil)
                    }.padding(.top, 21).padding(.bottom, 29)
                }
            }
            .disabled(model.zoom)
            if model.zoom, let shot = model.current, let image = model.image {
                Inspection(shot: shot, preview: image) { model.zoom = false }.id(shot.id)
            }
        }.preferredColorScheme(.light)
            .alert(
                "Flick",
                isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })
            ) {
                Button("OK") {}
            } message: {
                Text(model.error ?? "")
            }
            .alert("Reset review history?", isPresented: $resetting) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) { model.reset() }
            } message: {
                Text("This clears review decisions and session undo. Files and Trash stay untouched.")
            }
            .background(Button("") { settings.toggle() }.keyboardShortcut(",").hidden())
    }
}
