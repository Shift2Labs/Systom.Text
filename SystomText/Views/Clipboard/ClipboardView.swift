#if canImport(SystomSyntax)
import SystomSyntax
#endif
import SwiftUI

struct ClipboardView: View {
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var cheatsheets: CheatsheetStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var formatters: FormatterStore

    @Binding var statusMessage: String?
    var onStageInScratchpad: (String) -> Void
    var onNavigateScratchpad: () -> Void

    @State private var searchText = ""
    @State private var languageOverride: SyntaxLanguage?
    @State private var wordWrap = true
    @State private var selectionStats: TextStats?
    @State private var trayExpanded = false
    @State private var pointerOverPill = false
    @State private var pointerOverTray = false
    @State private var pointerOverPreview = false
    @State private var hideTrayWorkItem: DispatchWorkItem?
    @State private var previewedID: UUID?
    @State private var hoveredRowID: UUID?
    @FocusState private var searchFieldFocused: Bool

    private var trayWidth: CGFloat { ClipboardHistoryTrayModel.trayWidth }
    private var previewWidth: CGFloat { ClipboardHistoryTrayModel.previewWidth }
    private var pillWidth: CGFloat { ClipboardHistoryTrayModel.pillWidth }
    private var pillHeight: CGFloat { ClipboardHistoryTrayModel.pillHeight }
    private var hoverExitGrace: TimeInterval { ClipboardHistoryTrayModel.hoverExitGrace }

    private var isAnchored: Bool { settings.historyTrayAnchored }

    var body: some View {
        Group {
            if isAnchored {
                anchoredLayout
            } else {
                hoverOverlayLayout
            }
        }
        .clipped()
        .onAppear {
            wordWrap = settings.wordWrapDefault
            if isAnchored {
                trayExpanded = true
            }
        }
        .onChange(of: searchText) { _, value in
            clipboard.setSearchQuery(value)
        }
        .onChange(of: clipboard.currentText) { _, _ in
            if let previewedID,
               !clipboard.entries.contains(where: { $0.id == previewedID }) {
                self.previewedID = nil
            }
        }
        .onChange(of: settings.historyTrayAnchored) { _, anchored in
            hideTrayWorkItem?.cancel()
            hideTrayWorkItem = nil
            if anchored {
                withAnimation(.easeInOut(duration: 0.2)) {
                    trayExpanded = true
                }
            } else {
                pointerOverPill = false
                pointerOverTray = false
                pointerOverPreview = false
                searchFieldFocused = false
                withAnimation(.easeInOut(duration: 0.2)) {
                    trayExpanded = false
                    previewedID = ClipboardHistoryTrayModel.previewSelection(
                        afterTrayExpanded: false,
                        current: nil
                    )
                }
            }
        }
        .onChange(of: searchFieldFocused) { _, _ in
            updateTrayVisibility()
        }
        .onDisappear {
            hideTrayWorkItem?.cancel()
            clipboard.flushPendingEditSync()
        }
    }

    // MARK: - Layouts

    private var anchoredLayout: some View {
        HStack(spacing: 0) {
            ZStack(alignment: .trailing) {
                mainWorkspace
                if let previewed = previewedEntry {
                    historyPreview(previewed)
                        .padding(.trailing, 8)
                        .padding(.vertical, 16)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            historyTray
        }
    }

    private var hoverOverlayLayout: some View {
        ZStack(alignment: .trailing) {
            mainWorkspace
                // AppKit NSTextView under an overlay steals clicks unless disabled.
                .allowsHitTesting(
                    ClipboardHistoryTrayModel.mainWorkspaceAllowsHitTesting(
                        isAnchored: false,
                        isTrayExpanded: trayExpanded
                    )
                )

            if trayExpanded, let previewed = previewedEntry {
                historyPreview(previewed)
                    .padding(.trailing, trayWidth + ClipboardHistoryTrayModel.previewTrailingGap)
                    .padding(.vertical, ClipboardHistoryTrayModel.previewVerticalInset)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .onHover { hovering in
                        pointerOverPreview = hovering
                        updateTrayVisibility()
                    }
            }

            // Mount the tray only while expanded so a collapsed/offset tray cannot
            // keep a ~280pt-wide .onHover hit area over the editor and toolbar.
            if trayExpanded {
                historyTray
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .onHover { hovering in
                        pointerOverTray = hovering
                        updateTrayVisibility()
                    }
            }

            // Compact trailing pill only — bounded frame, never full-height/full-width.
            if ClipboardHistoryTrayModel.pillAllowsHitTesting(
                isAnchored: false,
                isTrayExpanded: trayExpanded
            ) {
                historyHoverPill
                    .transition(.opacity)
                    .onHover { hovering in
                        pointerOverPill = hovering
                        updateTrayVisibility()
                    }
                    .onTapGesture {
                        pointerOverPill = true
                        updateTrayVisibility()
                    }
            }
        }
        .onChange(of: trayExpanded) { _, expanded in
            if !expanded {
                pointerOverTray = false
                pointerOverPreview = false
            }
        }
    }

    // MARK: - Main workspace

    private var mainWorkspace: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            statsFooter
            Divider()
            editor
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Text("Clipboard")
                .font(.headline)
            languagePill
            if clipboard.isPaused {
                Text("History paused")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Wrap", isOn: $wordWrap)
                .toggleStyle(.checkbox)
            Button("Format") {
                formatCurrent()
            }
            .help("Format current clipboard")
            Button("Compact") {
                compactCurrent()
            }
            .help("Compact / minify current clipboard")
            Button("Stage in Scratchpad") {
                onStageInScratchpad(clipboard.currentText)
                onNavigateScratchpad()
            }
            Button("Save as Cheatsheet") {
                let title = "From Clipboard \(Date().formatted(date: .numeric, time: .shortened))"
                _ = cheatsheets.add(title: title, body: clipboard.currentText)
                statusMessage = "Saved cheatsheet"
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var languagePill: some View {
        let detected = detectedLanguage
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
            text: currentTextBinding,
            isEditable: true,
            fontSize: settings.fontSize,
            wordWrap: wordWrap,
            showLineNumbers: settings.lineNumbersDefault,
            language: resolvedLanguage,
            onSelectionStats: { selectionStats = $0 }
        )
    }

    private var currentTextBinding: Binding<String> {
        Binding(
            get: { clipboard.currentText },
            set: { clipboard.updateCurrentTextFromEditor($0) }
        )
    }

    private var statsFooter: some View {
        let stats = selectionStats ?? TextStats.measure(clipboard.currentText)
        return StatsBarView(
            stats: stats,
            kind: ContentDetector.detect(clipboard.currentText)
        )
    }

    private var detectedLanguage: SyntaxLanguage {
        SyntaxLanguage.detect(fileName: nil, content: clipboard.currentText)
    }

    private var resolvedLanguage: SyntaxLanguage {
        languageOverride ?? detectedLanguage
    }

    private var formatContext: FormatCoordinator.Context {
        FormatCoordinator.Context.from(settings: settings, formatters: formatters)
    }

    private func formatCurrent() {
        do {
            let result = try FormatCoordinator.format(
                clipboard.currentText,
                languageHint: languageOverride,
                context: formatContext
            )
            clipboard.replaceCurrentText(result.output)
            statusMessage = result.message ?? "Formatted"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func compactCurrent() {
        do {
            let result = try FormatCoordinator.compact(
                clipboard.currentText,
                languageHint: languageOverride,
                context: formatContext
            )
            clipboard.replaceCurrentText(result.output)
            statusMessage = result.message ?? "Compacted"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    // MARK: - History tray

    /// Compact right-edge History pill — sole collapsed hover/click reveal target.
    /// Frame matches `ClipboardHistoryTrayModel.pillFrame` (not a full-height strip).
    private var historyHoverPill: some View {
        VStack(spacing: 10) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 14, weight: .semibold))
            Text("History")
                .font(.system(size: 9, weight: .bold))
                .tracking(0.6)
                .fixedSize()
                .rotationEffect(.degrees(-90))
                .frame(width: 12, height: 44)
        }
        .foregroundStyle(Brand.emerald)
        .frame(width: pillWidth, height: pillHeight)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.94))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Brand.emerald.opacity(0.55), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.12), radius: 4, x: -1, y: 1)
        .help("Hover or click for clipboard history")
        .accessibilityLabel("Clipboard history")
        .accessibilityHint("Shows clipboard history")
    }

    private var historyTray: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("History")
                    .font(.headline)
                Button {
                    settings.historyTrayAnchored.toggle()
                } label: {
                    Image(systemName: isAnchored ? "pin.fill" : "pin")
                }
                .help(isAnchored ? "Switch to Hover Mode" : "Anchor History")
                .buttonStyle(.borderless)
                Spacer()
                Button {
                    clipboard.togglePaused()
                    statusMessage = clipboard.isPaused
                        ? "Clipboard history paused"
                        : "Clipboard history resumed"
                } label: {
                    Image(systemName: clipboard.isPaused ? "play.fill" : "pause.fill")
                }
                .help(clipboard.isPaused ? "Resume monitoring" : "Pause monitoring")
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            TextField("Search history", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .focused($searchFieldFocused)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if clipboard.filteredEntries.isEmpty {
                        Text("No clipboard history yet")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        ForEach(clipboard.filteredEntries) { entry in
                            historyRow(entry)
                                .background(historyRowBackground(for: entry.id))
                                .contentShape(Rectangle())
                                .onHover { hovering in
                                    // Hover highlights only — preview opens on click (see model).
                                    if hovering {
                                        hoveredRowID = entry.id
                                    } else if hoveredRowID == entry.id {
                                        hoveredRowID = nil
                                    }
                                }
                                .onTapGesture {
                                    previewedID = ClipboardHistoryTrayModel.previewSelection(
                                        afterSelecting: entry.id,
                                        current: previewedID
                                    )
                                }
                                .contextMenu {
                                    Button("Copy to Clipboard") {
                                        promote(entry)
                                    }
                                    Button(entry.isPinned ? "Unpin" : "Pin") {
                                        clipboard.togglePin(entry.id)
                                    }
                                    Button("Stage in Scratchpad") {
                                        onStageInScratchpad(entry.text)
                                    }
                                    Divider()
                                    Button("Delete", role: .destructive) {
                                        if previewedID == entry.id {
                                            previewedID = ClipboardHistoryTrayModel
                                                .dismissedPreviewSelection()
                                        }
                                        clipboard.delete(entry.id)
                                    }
                                }
                        }
                    }
                }
            }

            Divider()
            HStack {
                Button("Clear Unpinned") {
                    clipboard.clearUnpinned()
                    statusMessage = "Cleared unpinned history"
                }
                .disabled(clipboard.entries.allSatisfy(\.isPinned))
                Spacer()
            }
            .padding(10)
        }
        .frame(width: trayWidth)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .background {
            // Opaque enough to claim hit-testing above AppKit editor hosts.
            Rectangle().fill(.regularMaterial)
        }
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
        }
        .shadow(
            color: .black.opacity((!isAnchored && trayExpanded) ? 0.18 : 0),
            radius: 12,
            x: -4,
            y: 0
        )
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
                .foregroundStyle(.primary)
            if let source = entry.sourceAppName {
                Text(source)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func historyRowBackground(for id: UUID) -> Color {
        if previewedID == id {
            return Brand.emerald.opacity(0.14)
        }
        if hoveredRowID == id {
            return Color.primary.opacity(0.06)
        }
        return Color.clear
    }

    // MARK: - Preview

    private var previewedEntry: ClipboardEntry? {
        if let previewedID,
           let match = clipboard.entries.first(where: { $0.id == previewedID }) {
            return match
        }
        return nil
    }

    private func historyPreview(_ entry: ClipboardEntry) -> some View {
        let detected = SyntaxLanguage.detect(fileName: nil, content: entry.text)
        let language = languageOverride ?? detected
        let stats = TextStats.measure(entry.text)

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Preview")
                        .font(.headline)
                    HStack(spacing: 8) {
                        Text(entry.contentKind.badgeTitle)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Brand.emerald)
                        Text(entry.capturedAt, style: .time)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("\(stats.characters) chars")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(detected.displayName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        if let source = entry.sourceAppName {
                            Text(source)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                Spacer()
                Button("Copy to Clipboard") {
                    promote(entry)
                }
                .buttonStyle(.borderedProminent)
                .tint(Brand.emerald)
                .keyboardShortcut(.defaultAction)
                Button {
                    previewedID = ClipboardHistoryTrayModel.dismissedPreviewSelection()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("Close preview")
                .accessibilityLabel("Close preview")
            }
            .padding(12)

            Divider()

            HighlightedTextView(
                text: entry.text,
                language: language,
                fontSize: max(11, settings.fontSize - 1)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: previewWidth)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.regularMaterial)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.16), radius: 16, x: -2, y: 4)
    }

    private func promote(_ entry: ClipboardEntry) {
        if clipboard.promoteFromHistory(entry.id) {
            previewedID = ClipboardHistoryTrayModel.dismissedPreviewSelection()
            statusMessage = "Copied to clipboard"
        }
    }

    // MARK: - Tray hover state

    private func updateTrayVisibility() {
        if isAnchored {
            hideTrayWorkItem?.cancel()
            hideTrayWorkItem = nil
            trayExpanded = true
            return
        }

        let shouldShow = ClipboardHistoryTrayModel.shouldKeepExpanded(
            pointerOverPill: pointerOverPill,
            pointerOverTray: pointerOverTray,
            pointerOverPreview: pointerOverPreview,
            searchFieldFocused: searchFieldFocused,
            isAnchored: false
        )
        if shouldShow {
            hideTrayWorkItem?.cancel()
            hideTrayWorkItem = nil
            withAnimation(.easeInOut(duration: 0.2)) {
                trayExpanded = true
            }
            return
        }

        hideTrayWorkItem?.cancel()
        let work = DispatchWorkItem {
            withAnimation(.easeInOut(duration: 0.2)) {
                trayExpanded = false
                // Hover tray collapse clears the medium preview selection.
                previewedID = ClipboardHistoryTrayModel.previewSelection(
                    afterTrayExpanded: false,
                    current: nil
                )
            }
        }
        hideTrayWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + hoverExitGrace, execute: work)
    }
}
