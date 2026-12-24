import SwiftUI

struct ScratchpadView: View {
    @EnvironmentObject private var scratchpad: ScratchpadStore
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var settings: SettingsStore

    @Binding var statusMessage: String?

    @State private var wordWrap = true
    @State private var lineNumbers = true
    @State private var showDiff = false
    @State private var diffAgainstClipboard = true
    @State private var diffOtherTabID: UUID?
    @State private var renamingID: UUID?
    @State private var renameDraft = ""
    @State private var selectionStats: TextStats?

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider()
            toolbar
            Divider()
            if showDiff {
                DiffPaneView(result: currentDiff)
            } else {
                editor
            }
            Divider()
            statsFooter
        }
        .onAppear {
            wordWrap = settings.wordWrapDefault
            lineNumbers = settings.lineNumbersDefault
        }
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(scratchpad.documents) { doc in
                    tabChip(doc)
                }
                Button {
                    _ = scratchpad.add()
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderless)
                .help("New Tab (⌘T)")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .background(.bar)
    }

    private func tabChip(_ doc: ScratchpadDocument) -> some View {
        let selected = scratchpad.selectedID == doc.id
        return HStack(spacing: 6) {
            if renamingID == doc.id {
                TextField("Title", text: $renameDraft, onCommit: {
                    scratchpad.rename(renameDraft, for: doc.id)
                    renamingID = nil
                })
                .textFieldStyle(.plain)
                .frame(width: 120)
            } else {
                Text(doc.title)
                    .fontWeight(selected ? .semibold : .regular)
                    .lineLimit(1)
            }
            Button {
                scratchpad.close(doc.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(selected ? Brand.emerald.opacity(0.18) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .onTapGesture {
            scratchpad.select(doc.id)
        }
        .onTapGesture(count: 2) {
            renamingID = doc.id
            renameDraft = doc.title
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Text("Scratchpad")
                .font(.headline)
            Spacer()
            Toggle("Wrap", isOn: $wordWrap)
                .toggleStyle(.checkbox)
            Toggle("Diff", isOn: $showDiff)
                .toggleStyle(.checkbox)
            if showDiff {
                Picker("Against", selection: $diffAgainstClipboard) {
                    Text("Clipboard").tag(true)
                    Text("Other Tab").tag(false)
                }
                .frame(width: 140)
                if !diffAgainstClipboard {
                    Picker("Tab", selection: Binding(
                        get: { diffOtherTabID ?? scratchpad.documents.first(where: { $0.id != scratchpad.selectedID })?.id },
                        set: { diffOtherTabID = $0 }
                    )) {
                        ForEach(scratchpad.documents.filter { $0.id != scratchpad.selectedID }) { doc in
                            Text(doc.title).tag(Optional(doc.id))
                        }
                    }
                    .frame(width: 140)
                }
            }
            Button("Paste Clipboard → New Tab") {
                _ = scratchpad.pasteFromClipboard(clipboard.currentText)
                statusMessage = "Staged clipboard in new tab"
            }
            .keyboardShortcut("v", modifiers: [.command, .shift])
            Button("Copy") {
                if let body = scratchpad.selectedDocument?.body {
                    clipboard.copyToPasteboard(body)
                    statusMessage = "Copied tab to clipboard"
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var editor: some View {
        MonospaceEditorView(
            text: bindingForSelectedBody,
            isEditable: true,
            fontSize: settings.fontSize,
            wordWrap: wordWrap,
            showLineNumbers: lineNumbers,
            onSelectionStats: { selectionStats = $0 }
        )
    }

    private var bindingForSelectedBody: Binding<String> {
        Binding(
            get: { scratchpad.selectedDocument?.body ?? "" },
            set: { newValue in
                if let id = scratchpad.selectedID {
                    scratchpad.updateBody(newValue, for: id)
                }
            }
        )
    }

    private var currentDiff: DiffResult {
        let left = scratchpad.selectedDocument?.body ?? ""
        let right: String
        if diffAgainstClipboard {
            right = clipboard.currentText
        } else if let otherID = diffOtherTabID,
                  let other = scratchpad.documents.first(where: { $0.id == otherID }) {
            right = other.body
        } else {
            right = ""
        }
        return DiffEngine.compare(left: left, right: right)
    }

    private var statsFooter: some View {
        let body = scratchpad.selectedDocument?.body ?? ""
        let stats = selectionStats ?? TextStats.measure(body)
        return StatsBarView(stats: stats, kind: ContentDetector.detect(body))
    }
}
