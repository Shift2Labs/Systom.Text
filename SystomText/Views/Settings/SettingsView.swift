#if canImport(SystomSyntax)
import SystomSyntax
#endif
import AppKit
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case clipboard
    case editor
    case formatters

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .clipboard: return "Clipboard"
        case .editor: return "Editor"
        case .formatters: return "Formatters"
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "gearshape"
        case .clipboard: return "doc.on.clipboard"
        case .editor: return "textformat"
        case .formatters: return "wrench.and.screwdriver"
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var clipboard: ClipboardHistoryStore
    @EnvironmentObject private var cheatsheets: CheatsheetStore
    @EnvironmentObject private var formatters: FormatterStore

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

                formattersTab
                    .tabItem {
                        Label(SettingsTab.formatters.title, systemImage: SettingsTab.formatters.systemImage)
                    }
                    .tag(SettingsTab.formatters)
            }
        }
        .frame(width: 620, height: 520)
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

    private var formattersTab: some View {
        Form {
            Section {
                ForEach(Array(formatters.formatters.enumerated()), id: \.element.id) { index, formatter in
                    FormatterEditorRow(
                        formatter: formatterBinding(for: formatter.id),
                        canMoveUp: index > 0,
                        canMoveDown: index < formatters.formatters.count - 1,
                        onMoveUp: { formatters.move(id: formatter.id, direction: -1) },
                        onMoveDown: { formatters.move(id: formatter.id, direction: 1) },
                        onDelete: { formatters.remove(id: formatter.id) }
                    )
                }

                HStack {
                    Button("Add Command Formatter") {
                        formatters.add(CLIFormatter.makeEmptyCommand())
                    }
                    Button("Auto-detect installed tools") {
                        formatters.autoDetectInstalledTools()
                    }
                }

                if let message = formatters.detectionMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let error = formatters.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } header: {
                Text("Formatters")
            } footer: {
                Text(
                    "Command formatters read the buffer on stdin and must print formatted text on stdout. "
                        + "Use {file} / {path} for a synthetic filename (helps Prettier). "
                        + "Built-ins cover JSON/XML; shell one-liners use a built-in JS/Python formatter when no CLI is configured."
                )
                .font(.caption)
            }
        }
        .formStyle(.grouped)
    }

    private func formatterBinding(for id: UUID) -> Binding<CLIFormatter> {
        Binding(
            get: {
                formatters.formatter(id: id)
                    ?? CLIFormatter(id: id, name: "Missing", kind: .command)
            },
            set: { formatters.update($0) }
        )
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

// MARK: - Formatter row

private struct FormatterEditorRow: View {
    @Binding var formatter: CLIFormatter
    var canMoveUp: Bool
    var canMoveDown: Bool
    var onMoveUp: () -> Void
    var onMoveDown: () -> Void
    var onDelete: () -> Void

    @State private var patternsText = ""
    @State private var languagesText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Toggle("", isOn: $formatter.enabled)
                    .labelsHidden()
                    .help(formatter.enabled ? "Enabled" : "Disabled")

                TextField("Name", text: $formatter.name)
                    .textFieldStyle(.roundedBorder)

                if formatter.isBuiltin {
                    Text("Built-in")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: Capsule())
                }

                Spacer(minLength: 0)

                Button(action: onMoveUp) {
                    Image(systemName: "chevron.up")
                }
                .buttonStyle(.borderless)
                .disabled(!canMoveUp)

                Button(action: onMoveDown) {
                    Image(systemName: "chevron.down")
                }
                .buttonStyle(.borderless)
                .disabled(!canMoveDown)

                if !formatter.isBuiltin {
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                }
            }

            if !formatter.isBuiltin {
                Picker("Engine", selection: $formatter.kind) {
                    ForEach(CLIFormatterKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
            } else {
                Text(formatter.kind.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if formatter.kind == .command {
                Text("Command (stdin → stdout)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextEditor(text: $formatter.command)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 52, maxHeight: 100)
                    .border(Color.secondary.opacity(0.25))
            }

            Text("Languages (comma-separated raw values, e.g. javascript,json)")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("javascript, typescript", text: $languagesText)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .onChange(of: languagesText) { _, newValue in
                    let parsed = newValue
                        .split(separator: ",")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .compactMap(SyntaxLanguage.init(rawValue:))
                    if parsed != formatter.languages {
                        formatter.languages = parsed
                    }
                }

            Text("Match patterns (one regex per line)")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextEditor(text: $patternsText)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 40, maxHeight: 72)
                .border(Color.secondary.opacity(0.25))
                .onChange(of: patternsText) { _, newValue in
                    let parsed = newValue
                        .split(whereSeparator: \.isNewline)
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                        .filter { !$0.isEmpty }
                    if parsed != formatter.matchPatterns {
                        formatter.matchPatterns = parsed
                    }
                }
        }
        .padding(.vertical, 6)
        .onAppear { syncEditors() }
        .onChange(of: formatter.id) { _, _ in syncEditors() }
    }

    private func syncEditors() {
        patternsText = formatter.matchPatterns.joined(separator: "\n")
        languagesText = formatter.languages.map(\.rawValue).joined(separator: ", ")
    }
}
