import SwiftUI

struct FileLocation: View {
    let url: URL
    @State private var showing = false
    @State private var hovering = false
    @State private var copied = false

    var body: some View {
        Button {
            copied = false
            showing.toggle()
        } label: {
            HStack(spacing: 4) {
                Text(verbatim: url.lastPathComponent)
                    .lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").font(.caption2)
            }
            .foregroundStyle(hovering || showing ? Color.accentColor : Color.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Click to see the full file path")
        .accessibilityHint("Show full file path")
        .popover(isPresented: $showing, arrowEdge: .top) { details }
    }

    var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Full file path").font(.headline)
            ViewThatFits(in: .vertical) {
                pathText
                ScrollView { pathText }
            }.frame(maxHeight: 190)
            HStack {
                Button {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    copied = pasteboard.setString(url.path, forType: .string)
                } label: {
                    Label(copied ? "Copied" : "Copy Path", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                Button("Show in Finder") {
                    showing = false
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
                Spacer()
                Button("Done") { showing = false }.keyboardShortcut(.cancelAction)
            }
        }.padding(18).frame(width: 440).foregroundStyle(.primary)
    }

    private var pathText: some View {
        Text(verbatim: url.path)
            .font(.system(size: 12, design: .monospaced))
            .textSelection(.enabled).lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
