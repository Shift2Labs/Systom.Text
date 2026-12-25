import Foundation

/// Transient staging note kept across launches.
struct ScratchpadDocument: Identifiable, Equatable, Codable {
    var id: UUID
    var title: String
    var body: String
    var updatedAt: Date
    /// Manual syntax language override (`SyntaxLanguage.rawValue`). `nil` = auto-detect.
    var languageOverride: String?

    init(
        id: UUID = UUID(),
        title: String = "Untitled",
        body: String = "",
        updatedAt: Date = Date(),
        languageOverride: String? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
        self.languageOverride = languageOverride
    }
}

/// File-backed multi-tab scratchpad with debounced autosave and reopen-last-closed.
@MainActor
final class ScratchpadStore: ObservableObject {
    @Published private(set) var documents: [ScratchpadDocument] = []
    @Published var selectedID: UUID?
    @Published private(set) var closedStack: [ScratchpadDocument] = []

    private let fileURL: URL
    private var saveWorkItem: DispatchWorkItem?
    private let saveDelay: TimeInterval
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

    init(fileURL: URL? = nil, saveDelay: TimeInterval = 0.35) {
        self.saveDelay = saveDelay
        if let fileURL {
            self.fileURL = fileURL
        } else {
            self.fileURL = Self.defaultFileURL()
        }
        load()
        if documents.isEmpty {
            let starter = ScratchpadDocument(
                title: "Scratch",
                body: ""
            )
            documents = [starter]
            selectedID = starter.id
            saveNow()
        } else if selectedID == nil {
            selectedID = documents.first?.id
        }
    }

    var selectedDocument: ScratchpadDocument? {
        guard let selectedID else { return documents.first }
        return documents.first { $0.id == selectedID }
    }

    func select(_ id: UUID) {
        selectedID = id
    }

    @discardableResult
    func add(title: String = "Untitled", body: String = "") -> ScratchpadDocument {
        let doc = ScratchpadDocument(title: title, body: body)
        documents.append(doc)
        selectedID = doc.id
        scheduleSave()
        return doc
    }

    @discardableResult
    func pasteFromClipboard(_ text: String) -> ScratchpadDocument {
        let preview = text
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let title: String
        if preview.isEmpty {
            title = "Clipboard"
        } else if preview.count <= 24 {
            title = preview
        } else {
            title = String(preview.prefix(24)) + "…"
        }
        return add(title: title, body: text)
    }

    func updateBody(_ body: String, for id: UUID) {
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return }
        documents[index].body = body
        documents[index].updatedAt = Date()
        scheduleSave()
    }

    func updateLanguageOverride(_ rawValue: String?, for id: UUID) {
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return }
        documents[index].languageOverride = rawValue
        documents[index].updatedAt = Date()
        scheduleSave()
    }

    func rename(_ title: String, for id: UUID) {
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        documents[index].title = trimmed.isEmpty ? "Untitled" : trimmed
        documents[index].updatedAt = Date()
        scheduleSave()
    }

    func closeSelected() {
        guard let selectedID else { return }
        close(selectedID)
    }

    func close(_ id: UUID) {
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return }
        let removed = documents.remove(at: index)
        closedStack.append(removed)
        if closedStack.count > 20 {
            closedStack.removeFirst(closedStack.count - 20)
        }
        if documents.isEmpty {
            let starter = ScratchpadDocument(title: "Scratch", body: "")
            documents = [starter]
            selectedID = starter.id
        } else if selectedID == id {
            let nextIndex = min(index, documents.count - 1)
            selectedID = documents[nextIndex].id
        }
        scheduleSave()
    }

    @discardableResult
    func reopenLastClosed() -> ScratchpadDocument? {
        guard let doc = closedStack.popLast() else { return nil }
        documents.append(doc)
        selectedID = doc.id
        scheduleSave()
        return doc
    }

    func delete(_ id: UUID) {
        close(id)
    }

    func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            documents = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            documents = try decoder.decode([ScratchpadDocument].self, from: data)
        } catch {
            documents = []
        }
    }

    func scheduleSave() {
        saveWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.saveNow()
            }
        }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + saveDelay, execute: work)
    }

    func saveNow() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(documents)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // Persistence failures are non-fatal; keep in-memory state.
        }
    }

    /// Immediate save alias used by tests / shutdown.
    func save() {
        saveNow()
    }

    static func defaultFileURL() -> URL {
        SettingsStore.applicationSupportDirectory()
            .appendingPathComponent("scratchpads.json")
    }
}
