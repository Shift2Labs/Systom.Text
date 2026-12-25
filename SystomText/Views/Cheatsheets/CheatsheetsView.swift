#if canImport(SystomSyntax)
import SystomSyntax
#endif
import AppKit
import SwiftUI

struct CheatsheetsView: View {
    @EnvironmentObject private var cheatsheets: CheatsheetStore
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var settings: SettingsStore

    @Binding var statusMessage: String?

    @State private var searchText = ""
    @State private var showRendered = true
    @State private var copiedSnippetID: String?

    var body: some View {
        HSplitView {
            sidebar
                .frame(minWidth: 200, idealWidth: 240, maxWidth: 300)
            detail
                .frame(minWidth: 360)
        }
        .onChange(of: searchText) { _, value in
            cheatsheets.searchQuery = value
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Search sheets", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                Button {
                    _ = cheatsheets.add(title: "New Cheatsheet", body: "# New Cheatsheet\n\n")
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderless)
            }
            .padding(10)

            List(selection: Binding(
                get: { cheatsheets.selectedID },
                set: { if let id = $0 { cheatsheets.select(id) } }
            )) {
                ForEach(cheatsheets.orderedSheets) { sheet in
                    HStack {
                        if sheet.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(Brand.emerald)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sheet.title)
                                .fontWeight(cheatsheets.selectedID == sheet.id ? .semibold : .regular)
                            if !sheet.tags.isEmpty {
                                Text(sheet.tags.joined(separator: ", "))
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .tag(sheet.id)
                    .contextMenu {
                        Button(sheet.isPinned ? "Unpin" : "Pin") {
                            cheatsheets.togglePin(sheet.id)
                        }
                        Button("Delete", role: .destructive) {
                            cheatsheets.delete(sheet.id)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var detail: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if let sheet = cheatsheets.selectedSheet {
                    TextField(
                        "Title",
                        text: Binding(
                            get: { sheet.title },
                            set: { cheatsheets.rename($0, for: sheet.id) }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(.headline)
                } else {
                    Text("Cheatsheets")
                        .font(.headline)
                }
                Spacer()
                Picker("View", selection: $showRendered) {
                    Text("Edit").tag(false)
                    Text("Rendered").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
                Button("Copy All") {
                    if let body = cheatsheets.selectedSheet?.body {
                        clipboard.copyToPasteboard(body)
                        statusMessage = "Copied cheatsheet"
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)

            Divider()

            if let sheet = cheatsheets.selectedSheet {
                if showRendered {
                    renderedView(sheet)
                } else {
                    MonospaceEditorView(
                        text: Binding(
                            get: { sheet.body },
                            set: { cheatsheets.updateBody($0, for: sheet.id) }
                        ),
                        fontSize: settings.fontSize,
                        wordWrap: true,
                        language: SyntaxLanguage.detect(fileName: nil, content: sheet.body)
                    )
                }
            } else {
                ContentUnavailableView(
                    "No Cheatsheet",
                    systemImage: "book",
                    description: Text("Create a sheet or pick one from the sidebar.")
                )
            }
        }
    }

    private func renderedView(_ sheet: Cheatsheet) -> some View {
        let blocks = MarkdownSnippetParser.parse(sheet.body)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(blocks) { block in
                    switch block {
                    case .heading(_, let level, let text):
                        Text(text)
                            .font(headingFont(level))
                            .foregroundStyle(.primary)
                    case .paragraph(_, let text):
                        Text(text)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    case .listItem(_, let text):
                        HStack(alignment: .top, spacing: 8) {
                            Text("•")
                            Text(text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    case .code(_, let language, let code):
                        codeBlock(id: block.id, language: language, code: code)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func codeBlock(id: String, language: String?, code: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text((language?.isEmpty == false) ? (language ?? "snippet") : "snippet")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    clipboard.copyToPasteboard(code)
                    copiedSnippetID = id
                    statusMessage = "Copied snippet"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        if copiedSnippetID == id {
                            copiedSnippetID = nil
                        }
                    }
                } label: {
                    Text(copiedSnippetID == id ? "Copied" : "Copy")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Brand.emerald)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(nsColor: .controlBackgroundColor))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(10)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: return .largeTitle.weight(.semibold)
        case 2: return .title2.weight(.semibold)
        case 3: return .title3.weight(.semibold)
        default: return .headline
        }
    }
}
