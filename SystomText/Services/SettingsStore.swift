import Combine
import Foundation

enum AppearancePreference: String, CaseIterable, Identifiable, Codable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

/// Persisted app preferences (UserDefaults-backed).
@MainActor
final class SettingsStore: ObservableObject {
    private enum Keys {
        static let prefix = "systom.text."
        static let historyEnabled = prefix + "historyEnabled"
        static let maxHistory = prefix + "maxHistory"
        static let retentionDays = prefix + "retentionDays"
        static let ignoredBundles = prefix + "ignoredBundles"
        static let showMenuBar = prefix + "showMenuBar"
        static let launchAtLogin = prefix + "launchAtLogin"
        static let appearance = prefix + "appearance"
        static let fontSize = prefix + "fontSize"
        static let indentWidth = prefix + "indentWidth"
        static let wordWrap = prefix + "wordWrap"
        static let lineNumbers = prefix + "lineNumbers"
        static let cheatsheetsFolder = prefix + "cheatsheetsFolder"
        static let hotkeyEnabled = prefix + "hotkeyEnabled"
        static let hotkeyKeyCode = prefix + "hotkeyKeyCode"
        static let hotkeyModifiers = prefix + "hotkeyModifiers"
        static let monitoringPaused = prefix + "monitoringPaused"
        static let historyTrayAnchored = ClipboardHistoryTrayModel.anchoredDefaultsKey
    }

    @Published var historyEnabled: Bool {
        didSet { defaults.set(historyEnabled, forKey: Keys.historyEnabled) }
    }

    @Published var maxHistoryItems: Int {
        didSet { defaults.set(maxHistoryItems, forKey: Keys.maxHistory) }
    }

    /// 0 means forever.
    @Published var retentionDays: Int {
        didSet { defaults.set(retentionDays, forKey: Keys.retentionDays) }
    }

    @Published var ignoredBundleIDs: [String] {
        didSet { defaults.set(ignoredBundleIDs, forKey: Keys.ignoredBundles) }
    }

    @Published var showMenuBarExtra: Bool {
        didSet { defaults.set(showMenuBarExtra, forKey: Keys.showMenuBar) }
    }

    @Published var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    @Published var appearance: AppearancePreference {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    @Published var fontSize: Double {
        didSet { defaults.set(fontSize, forKey: Keys.fontSize) }
    }

    @Published var indentWidth: Int {
        didSet { defaults.set(indentWidth, forKey: Keys.indentWidth) }
    }

    @Published var wordWrapDefault: Bool {
        didSet { defaults.set(wordWrapDefault, forKey: Keys.wordWrap) }
    }

    @Published var lineNumbersDefault: Bool {
        didSet { defaults.set(lineNumbersDefault, forKey: Keys.lineNumbers) }
    }

    @Published var cheatsheetsFolderPath: String {
        didSet { defaults.set(cheatsheetsFolderPath, forKey: Keys.cheatsheetsFolder) }
    }

    @Published var hotkeyEnabled: Bool {
        didSet { defaults.set(hotkeyEnabled, forKey: Keys.hotkeyEnabled) }
    }

    /// Carbon virtual key code. Default Space = 0x31.
    @Published var hotkeyKeyCode: UInt32 {
        didSet { defaults.set(Int(hotkeyKeyCode), forKey: Keys.hotkeyKeyCode) }
    }

    /// Carbon modifier flags. Default control+option.
    @Published var hotkeyModifiers: UInt32 {
        didSet { defaults.set(Int(hotkeyModifiers), forKey: Keys.hotkeyModifiers) }
    }

    @Published var monitoringPaused: Bool {
        didSet { defaults.set(monitoringPaused, forKey: Keys.monitoringPaused) }
    }

    /// When true, the Clipboard history tray stays docked beside the editor.
    /// When false (default), it uses right-edge pill hover show/hide.
    @Published var historyTrayAnchored: Bool {
        didSet { defaults.set(historyTrayAnchored, forKey: Keys.historyTrayAnchored) }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        historyEnabled = defaults.object(forKey: Keys.historyEnabled) as? Bool ?? true
        maxHistoryItems = defaults.object(forKey: Keys.maxHistory) as? Int ?? 200
        retentionDays = defaults.object(forKey: Keys.retentionDays) as? Int ?? 30
        ignoredBundleIDs = defaults.stringArray(forKey: Keys.ignoredBundles)
            ?? ClipboardPrivacy.defaultIgnoredBundleIDs
        showMenuBarExtra = defaults.object(forKey: Keys.showMenuBar) as? Bool ?? true
        launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        if let raw = defaults.string(forKey: Keys.appearance),
           let value = AppearancePreference(rawValue: raw) {
            appearance = value
        } else {
            appearance = .system
        }
        fontSize = defaults.object(forKey: Keys.fontSize) as? Double ?? 13
        indentWidth = defaults.object(forKey: Keys.indentWidth) as? Int ?? 2
        wordWrapDefault = defaults.object(forKey: Keys.wordWrap) as? Bool ?? true
        lineNumbersDefault = defaults.object(forKey: Keys.lineNumbers) as? Bool ?? true
        if let path = defaults.string(forKey: Keys.cheatsheetsFolder), !path.isEmpty {
            cheatsheetsFolderPath = path
        } else {
            cheatsheetsFolderPath = Self.defaultCheatsheetsFolder().path
        }
        hotkeyEnabled = defaults.object(forKey: Keys.hotkeyEnabled) as? Bool ?? true
        // kVK_Space = 49, controlKey | optionKey
        // kVK_Space = 49; controlKey (0x1000) | optionKey (0x0800) = 0x1800
        hotkeyKeyCode = UInt32(defaults.object(forKey: Keys.hotkeyKeyCode) as? Int ?? 49)
        hotkeyModifiers = UInt32(defaults.object(forKey: Keys.hotkeyModifiers) as? Int ?? 0x1800)
        monitoringPaused = defaults.bool(forKey: Keys.monitoringPaused)
        historyTrayAnchored = defaults.bool(forKey: Keys.historyTrayAnchored)
    }

    var cheatsheetsFolderURL: URL {
        URL(fileURLWithPath: cheatsheetsFolderPath, isDirectory: true)
    }

    var hotkeyDisplay: String {
        guard hotkeyEnabled else { return "Off" }
        var parts: [String] = []
        if hotkeyModifiers & 0x1000 != 0 { parts.append("⌃") } // controlKey
        if hotkeyModifiers & 0x0800 != 0 { parts.append("⌥") } // optionKey
        if hotkeyModifiers & 0x0200 != 0 { parts.append("⇧") } // shiftKey
        if hotkeyModifiers & 0x0100 != 0 { parts.append("⌘") } // cmdKey
        parts.append(keyCodeSymbol(hotkeyKeyCode))
        return parts.joined()
    }

    func addIgnoredBundleID(_ bundleID: String) {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !ignoredBundleIDs.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            return
        }
        ignoredBundleIDs.append(trimmed)
    }

    func removeIgnoredBundleID(_ bundleID: String) {
        ignoredBundleIDs.removeAll { $0.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    func resetIgnoredBundleIDsToDefaults() {
        ignoredBundleIDs = ClipboardPrivacy.defaultIgnoredBundleIDs
    }

    static func defaultCheatsheetsFolder() -> URL {
        applicationSupportDirectory()
            .appendingPathComponent("Cheatsheets", isDirectory: true)
    }

    static func applicationSupportDirectory() -> URL {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        return support.appendingPathComponent("Systom.Text", isDirectory: true)
    }

    private func keyCodeSymbol(_ keyCode: UInt32) -> String {
        switch keyCode {
        case 49: return "Space"
        case 36: return "↩"
        case 48: return "⇥"
        case 53: return "Esc"
        default: return "Key\(keyCode)"
        }
    }
}
