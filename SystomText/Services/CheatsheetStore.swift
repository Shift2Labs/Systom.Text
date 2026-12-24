import Foundation

/// Reusable reference snippet (shortcuts, snippets, commands).
struct Cheatsheet: Identifiable, Equatable, Codable {
    var id: UUID
    var title: String
    var body: String
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        body: String,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
    }
}

/// File-backed cheatsheet library with a starter JSON sheet.
@MainActor
final class CheatsheetStore: ObservableObject {
    @Published private(set) var sheets: [Cheatsheet] = []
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
        if sheets.isEmpty {
            let starter = Cheatsheet(
                title: "JSON tips",
                body: """
                # JSON quick tips

                - Pretty: Format JSON (toolbar)
                - Minify: Format → Minify JSON
                - Keys are sorted for stable diffs
                - Invalid JSON shows an error banner

                Example:
                {
                  "name": "Systom.Text",
                  "version": "0.1.0"
                }
                """
            )
            sheets = [starter]
            selectedID = starter.id
            save()
        } else if selectedID == nil {
            selectedID = sheets.first?.id
        }
    }

    var selectedSheet: Cheatsheet? {
        guard let selectedID else { return sheets.first }
        return sheets.first { $0.id == selectedID }
    }

    func select(_ id: UUID) {
        selectedID = id
    }

    @discardableResult
    func add(title: String, body: String = "") -> Cheatsheet {
        let sheet = Cheatsheet(title: title, body: body)
        sheets.insert(sheet, at: 0)
        selectedID = sheet.id
        save()
        return sheet
    }

    func updateBody(_ body: String, for id: UUID) {
        guard let index = sheets.firstIndex(where: { $0.id == id }) else { return }
        sheets[index].body = body
        sheets[index].updatedAt = Date()
        save()
    }

    func rename(_ title: String, for id: UUID) {
        guard let index = sheets.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        sheets[index].title = trimmed.isEmpty ? "Untitled" : trimmed
        sheets[index].updatedAt = Date()
        save()
    }

    func delete(_ id: UUID) {
        sheets.removeAll { $0.id == id }
        if selectedID == id {
            selectedID = sheets.first?.id
        }
        save()
    }

    func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            sheets = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            sheets = try decoder.decode([Cheatsheet].self, from: data)
        } catch {
            sheets = []
        }
    }

    func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(sheets)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // Persistence failures are non-fatal in v0.1.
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
            .appendingPathComponent("cheatsheets.json")
    }
}
