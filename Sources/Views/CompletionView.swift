import SwiftUI

struct CompletionView: View {
    @ObservedObject var model: ReviewViewModel
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle").font(.system(size: 48, weight: .light))
            Text(
                model.deep
                    ? "Deep Scan complete"
                    : model.keptMode ? "Kept stack complete" : "Confirmed stack complete"
            ).font(.system(size: 32, weight: .bold, design: .rounded))
            Text(
                "\(model.session.log.count) reviewed  ·  \(model.session.deleted) deleted  ·  \(model.session.log.count-model.session.deleted) kept  ·  \(model.storage) moved to Trash"
            ).foregroundStyle(.secondary)
            if !model.deep && !model.keptMode {
                Text("Deep Scan looks for possible screenshots, including photos and project files.").font(
                    .callout
                ).foregroundStyle(.secondary)
            }
            if model.session.skipped > 0 { Text("\(model.session.skipped) skipped this round") }
            if model.missed > 0 {
                Text("Some locations were unavailable. Check folder permissions.").foregroundStyle(.secondary)
            }
            HStack {
                Button(model.mode == .confirmed ? "Refresh" : "Back to confirmed") { model.scan() }
                if !model.deep { DeepScanButton { model.scan(.possible) } }
                if !model.keptMode && !model.session.kept.isEmpty {
                    Button("Review kept screenshots") { model.scan(.kept) }
                }
                Button("Done") { NSApp.terminate(nil) }
            }.buttonStyle(ScanButtonStyle())
        }
    }
}
