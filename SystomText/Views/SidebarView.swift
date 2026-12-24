import SwiftUI

struct SidebarView: View {
    @Binding var selection: SidebarSection
    @ObservedObject var clipboard: ClipboardHistoryStore
    @ObservedObject var scratchpad: ScratchpadStore
    @ObservedObject var cheatsheets: CheatsheetStore
    let onSelectClipboardEntry: (ClipboardEntry) -> Void

    var body: some View {
        List(selection: $selection) {
            Section("Workspace") {
                ForEach(SidebarSection.allCases) { section in
                    Label(section.title, systemImage: section.systemImage)
                        .tag(section)
                }
            }

            switch selection {
            case .clipboard:
                Section("History") {
                    if clipboard.entries.isEmpty {
                        Text("No clipboard history yet")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                    } else {
                        ForEach(clipboard.entries) { entry in
                            Button {
                                onSelectClipboardEntry(entry)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.preview)
                                        .lineLimit(2)
                                        .font(.system(.caption, design: .monospaced))
                                    Text(entry.capturedAt, style: .time)
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            case .scratchpad:
                Section("Notes") {
                    ForEach(scratchpad.documents) { doc in
                        Button {
                            scratchpad.select(doc.id)
                        } label: {
                            Text(doc.title)
                                .fontWeight(scratchpad.selectedID == doc.id ? .semibold : .regular)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .cheatsheets:
                Section("Sheets") {
                    ForEach(cheatsheets.sheets) { sheet in
                        Button {
                            cheatsheets.select(sheet.id)
                        } label: {
                            Text(sheet.title)
                                .fontWeight(cheatsheets.selectedID == sheet.id ? .semibold : .regular)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Systom.Text")
    }
}
