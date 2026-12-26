#if canImport(SystomSyntax)
import SystomSyntax
#endif
import SwiftUI

struct ScratchpadView: View {
    @EnvironmentObject private var scratchpad: ScratchpadStore
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var formatters: FormatterStore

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
            languagePill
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
            Button("Format") {
                formatSelected()
            }
            .help("Format buffer (shell one-liners, JSON, CLI formatters)")
            Button("Compact") {
                compactSelected()
            }
            .help("Compact / minify buffer")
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

    private var languagePill: some View {
        let detected = detectedLanguage
        let override = languageOverride
        let title: String
        if let override {
            title = override.displayName
        } else {
            title = "Auto (\(detected.displayName))"
        }

        return Menu {
            Button("Auto (\(detected.displayName))") {
                setLanguageOverride(nil)
            }
            Divider()
            ForEach(SyntaxLanguage.allCases) { language in
                Button(language.displayName) {
                    setLanguageOverride(language)
                }
            }
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Brand.emerald.opacity(0.14))
                .foregroundStyle(Brand.emerald)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .menuStyle(.borderlessButton)
        .help("Syntax language")
    }

    private var editor: some View {
        MonospaceEditorView(
            text: bindingForSelectedBody,
            isEditable: true,
            fontSize: settings.fontSize,
            wordWrap: wordWrap,
            showLineNumbers: lineNumbers,
            language: resolvedLanguage,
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

    private var languageOverride: SyntaxLanguage? {
        guard let raw = scratchpad.selectedDocument?.languageOverride else { return nil }
        return SyntaxLanguage(rawValue: raw)
    }

    private var detectedLanguage: SyntaxLanguage {
        let body = scratchpad.selectedDocument?.body ?? ""
        return SyntaxLanguage.detect(fileName: nil, content: body)
    }

    private var resolvedLanguage: SyntaxLanguage {
        languageOverride ?? detectedLanguage
    }

    private func setLanguageOverride(_ language: SyntaxLanguage?) {
        guard let id = scratchpad.selectedID else { return }
        scratchpad.updateLanguageOverride(language?.rawValue, for: id)
    }

    private var formatContext: FormatCoordinator.Context {
        FormatCoordinator.Context.from(settings: settings, formatters: formatters)
    }

    private func formatSelected() {
        guard let id = scratchpad.selectedID,
              let body = scratchpad.selectedDocument?.body else { return }
        do {
            let result = try FormatCoordinator.format(
                body,
                languageHint: languageOverride,
                context: formatContext
            )
            scratchpad.updateBody(result.output, for: id)
            statusMessage = result.message ?? "Formatted"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func compactSelected() {
        guard let id = scratchpad.selectedID,
              let body = scratchpad.selectedDocument?.body else { return }
        do {
            let result = try FormatCoordinator.compact(
                body,
                languageHint: languageOverride,
                context: formatContext
            )
            scratchpad.updateBody(result.output, for: id)
            statusMessage = result.message ?? "Compacted"
        } catch {
            statusMessage = error.localizedDescription
        }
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
