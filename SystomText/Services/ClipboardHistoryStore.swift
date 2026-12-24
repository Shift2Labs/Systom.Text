import AppKit
import Foundation

/// One captured clipboard text snapshot.
struct ClipboardEntry: Identifiable, Equatable, Codable {
    let id: UUID
    let text: String
    let capturedAt: Date

    init(id: UUID = UUID(), text: String, capturedAt: Date = Date()) {
        self.id = id
        self.text = text
        self.capturedAt = capturedAt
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
}

/// Polls the general pasteboard for text changes and keeps a short history.
@MainActor
final class ClipboardHistoryStore: ObservableObject {
    @Published private(set) var entries: [ClipboardEntry] = []
    @Published private(set) var currentText: String = ""

    private let maxEntries: Int
    private var lastChangeCount: Int = -1
    private var timer: Timer?

    init(maxEntries: Int = 50) {
        self.maxEntries = max(1, maxEntries)
    }

    func startMonitoring(pollInterval: TimeInterval = 0.75) {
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

    func refreshFromPasteboard(force: Bool) {
        let board = NSPasteboard.general
        let changeCount = board.changeCount
        guard force || changeCount != lastChangeCount else { return }
        lastChangeCount = changeCount

        let text = board.string(forType: .string) ?? ""
        currentText = text
        guard !text.isEmpty else { return }
        if entries.first?.text == text { return }
        entries.insert(ClipboardEntry(text: text), at: 0)
        if entries.count > maxEntries {
            entries = Array(entries.prefix(maxEntries))
        }
    }

    func copyToPasteboard(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
        lastChangeCount = board.changeCount
        currentText = text
    }

    /// Test helper: push an entry without touching the pasteboard.
    func record(_ text: String, at date: Date = Date()) {
        guard !text.isEmpty else { return }
        if entries.first?.text == text { return }
        entries.insert(ClipboardEntry(text: text, capturedAt: date), at: 0)
        if entries.count > maxEntries {
            entries = Array(entries.prefix(maxEntries))
        }
        currentText = text
    }

    func clear() {
        entries.removeAll()
    }
}
