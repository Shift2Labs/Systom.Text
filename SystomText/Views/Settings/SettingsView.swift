import AppKit
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case clipboard
    case editor

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .clipboard: return "Clipboard"
        case .editor: return "Editor"
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "gearshape"
        case .clipboard: return "doc.on.clipboard"
        case .editor: return "textformat"
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var cheatsheets: CheatsheetStore

    @State private var selectedTab: SettingsTab = .general
    @State private var newBundleID = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Settings")
                    .font(.title2.weight(.semibold))
                Spacer()
            }
            .padding()

            Divider()

            TabView(selection: $selectedTab) {
                generalTab
                    .tabItem { Label(SettingsTab.general.title, systemImage: SettingsTab.general.systemImage) }
                    .tag(SettingsTab.general)

                clipboardTab
                    .tabItem { Label(SettingsTab.clipboard.title, systemImage: SettingsTab.clipboard.systemImage) }
                    .tag(SettingsTab.clipboard)

                editorTab
                    .tabItem { Label(SettingsTab.editor.title, systemImage: SettingsTab.editor.systemImage) }
                    .tag(SettingsTab.editor)
            }
        }
        .frame(width: 580, height: 420)
        .onChange(of: settings.historyEnabled) { _, _ in clipboard.applySettings(settings) }
        .onChange(of: settings.maxHistoryItems) { _, _ in clipboard.applySettings(settings) }
        .onChange(of: settings.retentionDays) { _, _ in clipboard.applySettings(settings) }
        .onChange(of: settings.ignoredBundleIDs) { _, _ in clipboard.applySettings(settings) }
        .onChange(of: settings.launchAtLogin) { _, enabled in
            _ = LaunchAtLoginHelper.setEnabled(enabled)
        }
        .onChange(of: settings.cheatsheetsFolderPath) { _, path in
            cheatsheets.setFolder(URL(fileURLWithPath: path, isDirectory: true))
        }
    }

    private var generalTab: some View {
        Form {
            Section("Window") {
                Toggle("Show menu bar icon", isOn: $settings.showMenuBarExtra)
                Toggle("Launch at login", isOn: $settings.launchAtLogin)
                Picker("Appearance", selection: $settings.appearance) {
                    ForEach(AppearancePreference.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Global Hotkey") {
                Toggle("Enable global hotkey", isOn: $settings.hotkeyEnabled)
                HStack {
                    Text("Shortcut")
                    Spacer()
                    Text(settings.hotkeyDisplay)
                        .font(.body.monospaced())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                Text("Default is ⌃⌥Space. Change key codes in a future build; disable here if it conflicts.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Reset to ⌃⌥Space") {
                    settings.hotkeyKeyCode = 49
                    settings.hotkeyModifiers = 0x1800
                    settings.hotkeyEnabled = true
                }
            }
        }
        .formStyle(.grouped)
    }

    private var clipboardTab: some View {
        Form {
            Section("History") {
                Toggle("Enable clipboard history", isOn: $settings.historyEnabled)
                Stepper(value: $settings.maxHistoryItems, in: 20...500, step: 10) {
                    Text("Max items: \(settings.maxHistoryItems)")
                }
                Stepper(value: $settings.retentionDays, in: 0...365, step: 1) {
                    Text(
                        settings.retentionDays == 0
                            ? "Retention: forever"
                            : "Retention: \(settings.retentionDays) days"
                    )
                }
                Text("Pinned items never age out or count fully against the unpinned cap.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Ignored source apps") {
                ForEach(settings.ignoredBundleIDs, id: \.self) { bundleID in
                    HStack {
                        Text(bundleID)
                            .font(.system(.body, design: .monospaced))
                        Spacer()
                        Button(role: .destructive) {
                            settings.removeIgnoredBundleID(bundleID)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                HStack {
                    TextField("com.example.app", text: $newBundleID)
                        .textFieldStyle(.roundedBorder)
                    Button("Add") {
                        settings.addIgnoredBundleID(newBundleID)
                        newBundleID = ""
                    }
                    .disabled(newBundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Button("Reset password-manager defaults") {
                    settings.resetIgnoredBundleIDsToDefaults()
                }
            }
        }
        .formStyle(.grouped)
    }

    private var editorTab: some View {
        Form {
            Section("Editor") {
                HStack {
                    Text("Font size")
                    Slider(value: $settings.fontSize, in: 11...20, step: 1)
                    Text("\(Int(settings.fontSize))")
                        .monospacedDigit()
                        .frame(width: 28, alignment: .trailing)
                }
                Picker("Indent width", selection: $settings.indentWidth) {
                    Text("2 spaces").tag(2)
                    Text("4 spaces").tag(4)
                }
                .pickerStyle(.segmented)
                Toggle("Word wrap by default", isOn: $settings.wordWrapDefault)
                Toggle("Line numbers by default", isOn: $settings.lineNumbersDefault)
            }

            Section("Cheatsheets folder") {
                Text(settings.cheatsheetsFolderPath)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                HStack {
                    Button("Reveal in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting(
                            [URL(fileURLWithPath: settings.cheatsheetsFolderPath)]
                        )
                    }
                    Button("Choose…") {
                        chooseCheatsheetsFolder()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func chooseCheatsheetsFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = settings.cheatsheetsFolderURL
        if panel.runModal() == .OK, let url = panel.url {
            settings.cheatsheetsFolderPath = url.path
        }
    }
}
