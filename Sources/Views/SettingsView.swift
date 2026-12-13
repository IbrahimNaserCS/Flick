import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: ReviewViewModel
    @ObservedObject var preferences: SettingsViewModel
    @Binding var settings: Bool
    @Binding var resetting: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Settings").font(.headline)
            Picker("Show", selection: $preferences.sort) {
                ForEach(SortOrder.allCases, id: \.self) { order in Text(order.title).tag(order) }
            }
            .onChange(of: preferences.sort) { model.order() }
            Toggle("Sound effects", isOn: $preferences.sound)
            Divider()
            Text("Screenshot folders").bold()
            Text(
                "Flick searches Spotlight and checks your home folder for screenshot names and capture tags. Add folders for other locations."
            ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if !preferences.folders.isEmpty {
                ScrollView {
                    ForEach(preferences.folders, id: \.self) { path in
                        HStack {
                            Text(path).lineLimit(1).truncationMode(.middle).help(path)
                            Spacer()
                            Button("Remove") {
                                preferences.folders.removeAll { $0 == path }
                                settings = false
                                model.scan()
                            }
                        }
                    }
                }.frame(height: 90)
            }
            Button("Add folder…") {
                settings = false
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                panel.allowsMultipleSelection = true
                if panel.runModal() == .OK {
                    preferences.folders = Array(Set(preferences.folders + panel.urls.map(\.path))).sorted()
                    model.scan()
                }
            }
            Divider()
            if !model.deep {
                DeepScanButton {
                    settings = false
                    model.scan(.possible)
                }
            }
            Text(
                "Deep Scan checks local images on this Mac. Possible screenshots can include photos and project files. D moves the original to Trash."
            ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if model.mode != .confirmed {
                Button("Back to confirmed") {
                    settings = false
                    model.scan()
                }
            }
            if !model.keptMode {
                Button("Review kept screenshots") {
                    settings = false
                    model.scan(.kept)
                }
            }
            Button("Reset review history…") {
                settings = false
                resetting = true
            }
        }.padding(20).frame(width: 325).preferredColorScheme(.light)
    }
}
