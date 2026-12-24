import Foundation

/// Transient staging note kept across launches.
struct ScratchpadDocument: Identifiable, Equatable, Codable {
    var id: UUID
    var title: String
    var body: String
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String = "Untitled",
        body: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
    }
}

/// File-backed scratchpad list (Application Support by default).
@MainActor
final class ScratchpadStore: ObservableObject {
    @Published private(set) var documents: [ScratchpadDocument] = []
    @Published var selectedID: UUID?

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

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            self.fileURL = Self.defaultFileURL()
        }
        load()
        if documents.isEmpty {
            let starter = ScratchpadDocument(
                title: "Scratch",
                body: "Paste or type staging notes here.\n"
            )
            documents = [starter]
            selectedID = starter.id
            save()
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
        documents.insert(doc, at: 0)
        selectedID = doc.id
        save()
        return doc
    }

    func updateBody(_ body: String, for id: UUID) {
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return }
        documents[index].body = body
        documents[index].updatedAt = Date()
        save()
    }

    func rename(_ title: String, for id: UUID) {
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        documents[index].title = trimmed.isEmpty ? "Untitled" : trimmed
        documents[index].updatedAt = Date()
        save()
    }

    func delete(_ id: UUID) {
        documents.removeAll { $0.id == id }
        if selectedID == id {
            selectedID = documents.first?.id
        }
        save()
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

    func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(documents)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // Persistence failures are non-fatal in v0.1; keep in-memory state.
        }
    }

    static func defaultFileURL() -> URL {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first
            ?? FileManager.default.temporaryDirectory
        return support
            .appendingPathComponent("Systom.Text", isDirectory: true)
            .appendingPathComponent("scratchpads.json")
    }
}
