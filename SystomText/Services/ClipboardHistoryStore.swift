import AppKit
import Foundation

/// One captured clipboard text snapshot.
struct ClipboardEntry: Identifiable, Equatable, Codable {
    let id: UUID
    let text: String
    let capturedAt: Date
    var isPinned: Bool
    var sourceAppName: String?
    var sourceBundleID: String?

    init(
        id: UUID = UUID(),
        text: String,
        capturedAt: Date = Date(),
        isPinned: Bool = false,
        sourceAppName: String? = nil,
        sourceBundleID: String? = nil
    ) {
        self.id = id
        self.text = text
        self.capturedAt = capturedAt
        self.isPinned = isPinned
        self.sourceAppName = sourceAppName
        self.sourceBundleID = sourceBundleID
    }

    var preview: String {
        let collapsed = text
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if collapsed.count <= 80 {
            return collapsed.isEmpty ? "(empty)" : collapsed
        }
        let end = collapsed.index(collapsed.startIndex, offsetBy: 80)
        return String(collapsed[..<end]) + "…"
    }

    var contentKind: ContentKind {
        ContentDetector.detect(text)
    }
}

/// Polls the general pasteboard, filters sensitive sources, and persists history.
@MainActor
final class ClipboardHistoryStore: ObservableObject {
    @Published private(set) var entries: [ClipboardEntry] = []
    @Published private(set) var currentText: String = ""
    @Published private(set) var selectedID: UUID?
    @Published var isPaused: Bool = false {
        didSet { settings?.monitoringPaused = isPaused }
    }
    @Published private(set) var searchQuery: String = ""

    private weak var settings: SettingsStore?
    private var maxEntries: Int
    private var retentionDays: Int
    private var ignoredBundleIDs: [String]
    private var historyEnabled: Bool
    private var lastChangeCount: Int = -1
    private var timer: Timer?
    private let fileURL: URL
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    init(
        settings: SettingsStore? = nil,
        fileURL: URL? = nil,
        maxEntries: Int = 200,
        retentionDays: Int = 30,
        ignoredBundleIDs: [String] = ClipboardPrivacy.defaultIgnoredBundleIDs,
        historyEnabled: Bool = true
    ) {
        self.settings = settings
        self.maxEntries = settings?.maxHistoryItems ?? maxEntries
        self.retentionDays = settings?.retentionDays ?? retentionDays
        self.ignoredBundleIDs = settings?.ignoredBundleIDs ?? ignoredBundleIDs
        self.historyEnabled = settings?.historyEnabled ?? historyEnabled
        self.isPaused = settings?.monitoringPaused ?? false
        self.fileURL = fileURL ?? Self.defaultFileURL()
        load()
        pruneExpired()
        selectedID = entries.first?.id
    }

    var selectedEntry: ClipboardEntry? {
        if let selectedID, let match = entries.first(where: { $0.id == selectedID }) {
            return match
        }
        return nil
    }

    var filteredEntries: [ClipboardEntry] {
        let pinned = entries.filter(\.isPinned)
        let unpinned = entries.filter { !$0.isPinned }
        let ordered = pinned + unpinned
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return ordered }
        return ordered.filter {
            $0.text.localizedCaseInsensitiveContains(query)
                || ($0.sourceAppName?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var recentEntries: [ClipboardEntry] {
        Array(filteredEntries.prefix(8))
    }

    func bindSettings(_ settings: SettingsStore) {
        self.settings = settings
        applySettings(settings)
    }

    func applySettings(_ settings: SettingsStore) {
        maxEntries = settings.maxHistoryItems
        retentionDays = settings.retentionDays
        ignoredBundleIDs = settings.ignoredBundleIDs
        historyEnabled = settings.historyEnabled
        isPaused = settings.monitoringPaused
        pruneExpired()
        trimToMax()
        save()
    }

    func setSearchQuery(_ query: String) {
        searchQuery = query
    }

    func select(_ id: UUID?) {
        selectedID = id
    }

    func startMonitoring(pollInterval: TimeInterval = 0.5) {
        refreshFromPasteboard(force: true)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshFromPasteboard(force: false)
            }
        }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    func togglePaused() {
        isPaused.toggle()
    }

    func refreshFromPasteboard(force: Bool) {
        let board = NSPasteboard.general
        let changeCount = board.changeCount
        guard force || changeCount != lastChangeCount else { return }
        lastChangeCount = changeCount

        let types = board.types?.map(\.rawValue) ?? []
        if ClipboardPrivacy.shouldIgnore(types: types) {
            return
        }

        let frontApp = NSWorkspace.shared.frontmostApplication
        let bundleID = frontApp?.bundleIdentifier
        if ClipboardPrivacy.shouldIgnore(sourceBundleID: bundleID, ignoredBundleIDs: ignoredBundleIDs) {
            return
        }

        let text = board.string(forType: .string) ?? ""
        currentText = text
        guard historyEnabled, !isPaused, !text.isEmpty else { return }
        if entries.first?.text == text { return }

        let entry = ClipboardEntry(
            text: text,
            sourceAppName: frontApp?.localizedName,
            sourceBundleID: bundleID
        )
        entries.insert(entry, at: 0)
        selectedID = entry.id
        pruneExpired()
        trimToMax()
        save()
    }

    func copyToPasteboard(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
        lastChangeCount = board.changeCount
        currentText = text
    }

    func togglePin(_ id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isPinned.toggle()
        save()
    }

    func delete(_ id: UUID) {
        entries.removeAll { $0.id == id }
        if selectedID == id {
            selectedID = entries.first?.id
        }
        save()
    }

    func clearUnpinned() {
        entries.removeAll { !$0.isPinned }
        if let selectedID, !entries.contains(where: { $0.id == selectedID }) {
            self.selectedID = entries.first?.id
        }
        save()
    }

    /// Test helper: push an entry without touching the pasteboard.
    func record(
        _ text: String,
        at date: Date = Date(),
        isPinned: Bool = false,
        sourceBundleID: String? = nil,
        sourceAppName: String? = nil
    ) {
        guard !text.isEmpty else { return }
        if entries.first?.text == text { return }
        let entry = ClipboardEntry(
            text: text,
            capturedAt: date,
            isPinned: isPinned,
            sourceAppName: sourceAppName,
            sourceBundleID: sourceBundleID
        )
        entries.insert(entry, at: 0)
        currentText = text
        selectedID = entry.id
        pruneExpired()
        trimToMax()
        save()
    }

    /// Test / monitor helper: evaluate whether a hypothetical capture would be skipped.
    func wouldIgnore(types: [String], sourceBundleID: String?) -> Bool {
        if ClipboardPrivacy.shouldIgnore(types: types) { return true }
        return ClipboardPrivacy.shouldIgnore(
            sourceBundleID: sourceBundleID,
            ignoredBundleIDs: ignoredBundleIDs
        )
    }

    func clear() {
        entries.removeAll()
        selectedID = nil
        save()
    }

    func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            entries = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            entries = try decoder.decode([ClipboardEntry].self, from: data)
        } catch {
            entries = []
        }
    }

    func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(entries)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // Persistence failures are non-fatal; keep in-memory state.
        }
    }

    private func pruneExpired() {
        guard retentionDays > 0 else { return }
        let cutoff = Date().addingTimeInterval(-TimeInterval(retentionDays) * 86_400)
        entries.removeAll { entry in
            !entry.isPinned && entry.capturedAt < cutoff
        }
    }

    private func trimToMax() {
        let pinned = entries.filter(\.isPinned)
        var unpinned = entries.filter { !$0.isPinned }
        let budget = max(0, maxEntries - pinned.count)
        if unpinned.count > budget {
            unpinned = Array(unpinned.prefix(budget))
        }
        entries = pinned + unpinned
    }

    static func defaultFileURL() -> URL {
        SettingsStore.applicationSupportDirectory()
            .appendingPathComponent("clipboard-history.json")
    }
}
