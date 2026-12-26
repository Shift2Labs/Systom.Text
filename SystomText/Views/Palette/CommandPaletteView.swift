import SwiftUI

enum PaletteMode: String {
    case transformBuffer
    case transformClipboard
}

struct CommandPaletteView: View {
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var scratchpad: ScratchpadStore
    @EnvironmentObject private var cheatsheets: CheatsheetStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var formatters: FormatterStore

    @Binding var isPresented: Bool
    var bufferText: String
    var onApplyToBuffer: (String) -> Void
    var onNavigate: (SidebarSection) -> Void
    var onSelectScratchpad: (UUID) -> Void
    var onSelectCheatsheet: (UUID) -> Void

    @State private var query = ""
    @State private var mode: PaletteMode = .transformBuffer
    @State private var status: String?

    private var transforms: [TextTransformID] {
        TextTransformEngine.fuzzyMatches(query: query)
    }

    private var scratchMatches: [ScratchpadDocument] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return Array(scratchpad.documents.prefix(6)) }
        return scratchpad.documents.filter { $0.title.localizedCaseInsensitiveContains(q) }
    }

    private var sheetMatches: [Cheatsheet] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return Array(cheatsheets.orderedSheets.prefix(6)) }
        return cheatsheets.orderedSheets.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.tags.contains(where: {
                $0.localizedCaseInsensitiveContains(q)
            })
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Transform, jump to tab, or open cheatsheet…", text: $query)
                    .textFieldStyle(.plain)
                    .onSubmit { runFirstTransform() }
                Picker("", selection: $mode) {
                    Text("Buffer").tag(PaletteMode.transformBuffer)
                    Text("Clipboard").tag(PaletteMode.transformClipboard)
                }
                .labelsHidden()
                .frame(width: 120)
                Button("Esc") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(14)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    sectionHeader("Transforms")
                    ForEach(transforms.prefix(12)) { transform in
                        paletteRow(title: transform.title, subtitle: transform.category) {
                            run(transform)
                        }
                    }

                    if !scratchMatches.isEmpty {
                        sectionHeader("Scratchpad")
                        ForEach(scratchMatches.prefix(6)) { doc in
                            paletteRow(title: doc.title, subtitle: "Scratchpad") {
                                onNavigate(.scratchpad)
                                onSelectScratchpad(doc.id)
                                isPresented = false
                            }
                        }
                    }

                    if !sheetMatches.isEmpty {
                        sectionHeader("Cheatsheets")
                        ForEach(sheetMatches.prefix(6)) { sheet in
                            paletteRow(title: sheet.title, subtitle: "Cheatsheet") {
                                onNavigate(.cheatsheets)
                                onSelectCheatsheet(sheet.id)
                                isPresented = false
                            }
                        }
                    }
                }
                .padding(.vertical, 8)
            }

            if let status {
                Divider()
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
        }
        .frame(width: 560, height: 420)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 24, y: 10)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 2)
    }

    private func paletteRow(title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "return")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
    }

    private func runFirstTransform() {
        guard let first = transforms.first else { return }
        run(first)
    }

    private func run(_ id: TextTransformID) {
        let source = mode == .transformClipboard ? clipboard.currentText : bufferText
        let context = FormatCoordinator.Context.from(settings: settings, formatters: formatters)
        do {
            let result = try TextTransformEngine.apply(id, to: source, context: context)
            if mode == .transformClipboard {
                clipboard.replaceCurrentText(result.output)
                status = result.message ?? "Transformed clipboard"
            } else {
                onApplyToBuffer(result.output)
                status = result.message ?? "Applied to buffer"
            }
        } catch {
            status = error.localizedDescription
        }
    }
}
