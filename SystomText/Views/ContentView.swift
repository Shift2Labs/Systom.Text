import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var scratchpad: ScratchpadStore
    @EnvironmentObject private var cheatsheets: CheatsheetStore
    @EnvironmentObject private var settings: SettingsStore

    @State private var section: SidebarSection = .clipboard
    @State private var statusMessage: String?
    @State private var showPalette = false

    var body: some View {
        ZStack {
            NavigationSplitView {
                List(selection: $section) {
                    Section("Workspace") {
                        ForEach(SidebarSection.allCases) { item in
                            Label(item.title, systemImage: item.systemImage)
                                .tag(item)
                        }
                    }
                }
                .listStyle(.sidebar)
                .navigationSplitViewColumnWidth(min: 160, ideal: 180, max: 220)
                .safeAreaInset(edge: .bottom) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Brand.emerald)
                            .frame(width: 8, height: 8)
                        Text("Systom.Text")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text("v1.0.0")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(10)
                }
            } detail: {
                detail
            }

            if showPalette {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture { showPalette = false }
                CommandPaletteView(
                    isPresented: $showPalette,
                    bufferText: activeBufferText,
                    onApplyToBuffer: applyPaletteResult,
                    onNavigate: { section = $0 },
                    onSelectScratchpad: { scratchpad.select($0) },
                    onSelectCheatsheet: { cheatsheets.select($0) }
                )
            }
        }
        .frame(minWidth: 920, minHeight: 560)
        .onAppear {
            clipboard.bindSettings(settings)
            clipboard.startMonitoring()
            applyAppearance()
        }
        .onDisappear {
            scratchpad.saveNow()
            clipboard.stopMonitoring()
        }
        .onChange(of: settings.appearance) { _, _ in applyAppearance() }
        .onReceive(NotificationCenter.default.publisher(for: .systomNavigateSection)) { note in
            if let raw = note.userInfo?["section"] as? String,
               let value = SidebarSection(rawValue: raw) {
                section = value
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .systomShowPalette)) { _ in
            showPalette = true
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    clipboard.togglePaused()
                    statusMessage = clipboard.isPaused ? "History paused" : "History resumed"
                } label: {
                    Image(systemName: clipboard.isPaused ? "play.circle" : "pause.circle")
                }
                .help("Pause / resume clipboard history")

                Button {
                    showPalette = true
                } label: {
                    Image(systemName: "command")
                }
                .keyboardShortcut("k", modifiers: [.command])
                .help("Command palette (⌘K)")
            }
        }
        .overlay(alignment: .bottom) {
            if let statusMessage {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                    Text(statusMessage)
                        .lineLimit(2)
                    Spacer()
                    Button("Dismiss") { self.statusMessage = nil }
                        .buttonStyle(.borderless)
                }
                .font(.caption)
                .padding(10)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding()
            }
        }
        .background(sectionShortcuts)
    }

    @ViewBuilder
    private var detail: some View {
        switch section {
        case .clipboard:
            ClipboardView(
                statusMessage: $statusMessage,
                onStageInScratchpad: { text in
                    _ = scratchpad.pasteFromClipboard(text)
                    statusMessage = "Staged in Scratchpad"
                },
                onNavigateScratchpad: { section = .scratchpad }
            )
        case .scratchpad:
            ScratchpadView(statusMessage: $statusMessage)
        case .cheatsheets:
            CheatsheetsView(statusMessage: $statusMessage)
        }
    }

    private var activeBufferText: String {
        switch section {
        case .clipboard:
            return clipboard.selectedEntry?.text ?? clipboard.currentText
        case .scratchpad:
            return scratchpad.selectedDocument?.body ?? ""
        case .cheatsheets:
            return cheatsheets.selectedSheet?.body ?? ""
        }
    }

    private func applyPaletteResult(_ text: String) {
        switch section {
        case .clipboard:
            clipboard.copyToPasteboard(text)
            statusMessage = "Transformed & copied"
        case .scratchpad:
            if let id = scratchpad.selectedID {
                scratchpad.updateBody(text, for: id)
                statusMessage = "Applied to Scratchpad"
            }
        case .cheatsheets:
            if let id = cheatsheets.selectedID {
                cheatsheets.updateBody(text, for: id)
                statusMessage = "Applied to Cheatsheet"
            }
        }
        showPalette = false
    }

    private func applyAppearance() {
        switch settings.appearance {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private var sectionShortcuts: some View {
        ZStack {
            Button("") { section = .clipboard }
                .keyboardShortcut("1", modifiers: [.command])
                .opacity(0)
            Button("") { section = .scratchpad }
                .keyboardShortcut("2", modifiers: [.command])
                .opacity(0)
            Button("") { section = .cheatsheets }
                .keyboardShortcut("3", modifiers: [.command])
                .opacity(0)
            Button("") { _ = scratchpad.add() }
                .keyboardShortcut("t", modifiers: [.command])
                .opacity(0)
            Button("") { scratchpad.closeSelected() }
                .keyboardShortcut("w", modifiers: [.command])
                .opacity(0)
            Button("") { _ = scratchpad.reopenLastClosed() }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .opacity(0)
        }
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }
}
