import SwiftUI

struct EditorPaneView: View {
    let section: SidebarSection
    @Binding var text: String
    @Binding var statusMessage: String?
    let onFormatJSON: () -> Void
    let onMinifyJSON: () -> Void
    let onCopy: () -> Void
    let onRefreshClipboard: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let statusMessage {
                Divider()
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                    Text(statusMessage)
                        .lineLimit(2)
                    Spacer()
                    Button("Dismiss") {
                        self.statusMessage = nil
                    }
                    .buttonStyle(.borderless)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Text(section.title)
                .font(.headline)
            Spacer()
            if section == .clipboard {
                Button("Refresh", action: onRefreshClipboard)
                    .help("Read the current system clipboard")
            }
            Menu("Format") {
                Button("Pretty-print JSON", action: onFormatJSON)
                Button("Minify JSON", action: onMinifyJSON)
            }
            Button("Format JSON", action: onFormatJSON)
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .help("Pretty-print the editor contents as JSON")
            Button("Copy", action: onCopy)
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .help("Copy editor contents to the clipboard")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
