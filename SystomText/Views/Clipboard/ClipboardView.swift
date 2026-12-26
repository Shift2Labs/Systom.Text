#if canImport(SystomSyntax)
import SystomSyntax
#endif
import SwiftUI

struct ClipboardView: View {
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var scratchpad: ScratchpadStore
    @EnvironmentObject private var cheatsheets: CheatsheetStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var formatters: FormatterStore

    @Binding var statusMessage: String?
    var onStageInScratchpad: (String) -> Void
    var onNavigateScratchpad: () -> Void

    @State private var searchText = ""
    @State private var languageOverride: SyntaxLanguage?

    var body: some View {
        HSplitView {
            historyList
                .frame(minWidth: 220, idealWidth: 260, maxWidth: 340)
            inspector
                .frame(minWidth: 360)
        }
        .onChange(of: searchText) { _, value in
            clipboard.setSearchQuery(value)
        }
    }

    private var historyList: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Search history", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                Button {
                    clipboard.togglePaused()
                    statusMessage = clipboard.isPaused ? "Clipboard history paused" : "Clipboard history resumed"
                } label: {
                    Image(systemName: clipboard.isPaused ? "play.fill" : "pause.fill")
                }
                .help(clipboard.isPaused ? "Resume monitoring" : "Pause monitoring")
                .buttonStyle(.borderless)
            }
            .padding(10)

            List(selection: Binding(
                get: { clipboard.selectedID },
                set: { clipboard.select($0) }
            )) {
                Section("Live") {
                    liveRow
                }
                Section("History") {
                    if clipboard.filteredEntries.isEmpty {
                        Text("No clipboard history yet")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                    } else {
                        ForEach(clipboard.filteredEntries) { entry in
                            historyRow(entry)
                                .tag(entry.id)
                                .contextMenu {
                                    Button(entry.isPinned ? "Unpin" : "Pin") {
                                        clipboard.togglePin(entry.id)
                                    }
                                    Button("Copy") {
                                        clipboard.copyToPasteboard(entry.text)
                                        statusMessage = "Copied"
                                    }
                                    Button("Stage in Scratchpad") {
                                        onStageInScratchpad(entry.text)
                                    }
                                    Divider()
                                    Button("Delete", role: .destructive) {
                                        clipboard.delete(entry.id)
                                    }
                                }
                        }
                    }
                }
            }
            .listStyle(.sidebar)

            HStack {
                Button("Clear Unpinned") {
                    clipboard.clearUnpinned()
                    statusMessage = "Cleared unpinned history"
                }
                .disabled(clipboard.entries.allSatisfy(\.isPinned))
                Spacer()
            }
            .padding(8)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var liveRow: some View {
        Button {
            clipboard.refreshFromPasteboard(force: true)
            clipboard.select(nil)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .foregroundStyle(Brand.emerald)
                    Text("Current Clipboard")
                        .fontWeight(.semibold)
                    Spacer()
                    if clipboard.isPaused {
                        Text("Paused")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(clipboard.currentText.isEmpty ? "(empty)" : preview(clipboard.currentText))
                    .font(.system(.caption, design: .monospaced))
                    .lineLimit(2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func historyRow(_ entry: ClipboardEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if entry.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(Brand.emerald)
                }
                Text(entry.contentKind.badgeTitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Brand.emerald)
                Spacer()
                Text(entry.capturedAt, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Text(entry.preview)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(2)
            if let source = entry.sourceAppName {
                Text(source)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 2)
    }

    private var inspector: some View {
        let text = displayedText
        let kind = ContentDetector.detect(text)
        let detected = SyntaxLanguage.detect(fileName: nil, content: text)
        let language = languageOverride ?? detected
        let stats = TextStats.measure(text)

        return VStack(spacing: 0) {
            toolbar(for: text, kind: kind)
            Divider()
            HStack(spacing: 8) {
                StatsBarView(
                    stats: stats,
                    timestamp: clipboard.selectedEntry?.capturedAt,
                    sourceAppName: clipboard.selectedEntry?.sourceAppName,
                    kind: kind
                )
                languagePill(detected: detected)
            }
            .padding(.trailing, 10)
            Divider()
            HighlightedTextView(text: text, language: language, fontSize: settings.fontSize)
        }
    }

    private func languagePill(detected: SyntaxLanguage) -> some View {
        let title: String
        if let languageOverride {
            title = languageOverride.displayName
        } else {
            title = "Auto (\(detected.displayName))"
        }
        return Menu {
            Button("Auto (\(detected.displayName))") { languageOverride = nil }
            Divider()
            ForEach(SyntaxLanguage.allCases) { language in
                Button(language.displayName) { languageOverride = language }
            }
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(Brand.emerald.opacity(0.14))
                .foregroundStyle(Brand.emerald)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .menuStyle(.borderlessButton)
        .help("Syntax language")
    }

    private var displayedText: String {
        if let selected = clipboard.selectedEntry {
            return selected.text
        }
        return clipboard.currentText
    }

    private func toolbar(for text: String, kind: ContentKind) -> some View {
        HStack(spacing: 8) {
            Text("Clipboard")
                .font(.headline)
            Spacer()
            Button("Copy") {
                clipboard.copyToPasteboard(text)
                statusMessage = "Copied to clipboard"
            }
            Button("Format & Copy") {
                formatAndCopy(text)
            }
            Button("Stage in Scratchpad") {
                onStageInScratchpad(text)
                onNavigateScratchpad()
            }
            Button("Save as Cheatsheet") {
                let title = "From Clipboard \(Date().formatted(date: .numeric, time: .shortened))"
                _ = cheatsheets.add(title: title, body: text)
                statusMessage = "Saved cheatsheet"
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func formatAndCopy(_ text: String) {
        let context = FormatCoordinator.Context.from(settings: settings, formatters: formatters)
        do {
            let result = try FormatCoordinator.format(
                text,
                languageHint: languageOverride,
                context: context
            )
            clipboard.copyToPasteboard(result.output)
            statusMessage = result.message ?? "Formatted & copied"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func preview(_ text: String) -> String {
        let collapsed = text.replacingOccurrences(of: "\n", with: " ")
        if collapsed.count <= 80 { return collapsed }
        return String(collapsed.prefix(80)) + "…"
    }
}
