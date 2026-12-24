import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var scratchpad: ScratchpadStore
    @EnvironmentObject private var cheatsheets: CheatsheetStore

    @State private var section: SidebarSection = .clipboard
    @State private var editorText: String = ""
    @State private var statusMessage: String?
    @State private var didLoadInitial = false

    var body: some View {
        NavigationSplitView {
            SidebarView(
                selection: $section,
                clipboard: clipboard,
                scratchpad: scratchpad,
                cheatsheets: cheatsheets,
                onSelectClipboardEntry: { entry in
                    editorText = entry.text
                    statusMessage = "Loaded clipboard entry"
                }
            )
            .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 320)
        } detail: {
            EditorPaneView(
                section: section,
                text: $editorText,
                statusMessage: $statusMessage,
                onFormatJSON: formatJSON,
                onMinifyJSON: minifyJSON,
                onCopy: copyEditor,
                onRefreshClipboard: {
                    clipboard.refreshFromPasteboard(force: true)
                    editorText = clipboard.currentText
                    statusMessage = clipboard.currentText.isEmpty
                        ? "Clipboard is empty"
                        : "Refreshed from clipboard"
                }
            )
        }
        .onAppear {
            guard !didLoadInitial else { return }
            didLoadInitial = true
            loadSectionContent(section)
        }
        .onChange(of: section) { _, newValue in
            persistCurrentEditor()
            loadSectionContent(newValue)
        }
        .onChange(of: scratchpad.selectedID) { _, _ in
            guard section == .scratchpad else { return }
            editorText = scratchpad.selectedDocument?.body ?? ""
        }
        .onChange(of: cheatsheets.selectedID) { _, _ in
            guard section == .cheatsheets else { return }
            editorText = cheatsheets.selectedSheet?.body ?? ""
        }
        .onChange(of: editorText) { _, newValue in
            persistEditor(newValue)
        }
        .frame(minWidth: 780, minHeight: 480)
    }

    private func loadSectionContent(_ section: SidebarSection) {
        switch section {
        case .clipboard:
            clipboard.refreshFromPasteboard(force: true)
            editorText = clipboard.currentText
            if editorText.isEmpty {
                editorText = "{\n  \"hello\": \"Systom.Text\",\n  \"tip\": \"Click Format JSON\"\n}\n"
                statusMessage = "Starter JSON — replace with clipboard text anytime"
            } else {
                statusMessage = nil
            }
        case .scratchpad:
            editorText = scratchpad.selectedDocument?.body ?? ""
            statusMessage = nil
        case .cheatsheets:
            editorText = cheatsheets.selectedSheet?.body ?? ""
            statusMessage = nil
        }
    }

    private func persistCurrentEditor() {
        persistEditor(editorText)
    }

    private func persistEditor(_ text: String) {
        switch section {
        case .clipboard:
            break
        case .scratchpad:
            if let id = scratchpad.selectedID {
                scratchpad.updateBody(text, for: id)
            }
        case .cheatsheets:
            if let id = cheatsheets.selectedID {
                cheatsheets.updateBody(text, for: id)
            }
        }
    }

    private func formatJSON() {
        do {
            editorText = try TextFormatter.prettyPrintJSON(editorText)
            statusMessage = "JSON pretty-printed"
        } catch TextFormatter.Error.emptyInput {
            statusMessage = "Nothing to format"
        } catch {
            statusMessage = "Invalid JSON"
        }
    }

    private func minifyJSON() {
        do {
            editorText = try TextFormatter.minifyJSON(editorText)
            statusMessage = "JSON minified"
        } catch TextFormatter.Error.emptyInput {
            statusMessage = "Nothing to minify"
        } catch {
            statusMessage = "Invalid JSON"
        }
    }

    private func copyEditor() {
        clipboard.copyToPasteboard(editorText)
        statusMessage = "Copied to clipboard"
    }
}
