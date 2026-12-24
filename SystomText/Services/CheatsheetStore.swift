import Foundation

/// Reusable Markdown cheatsheet backed by a real `.md` file on disk.
struct Cheatsheet: Identifiable, Equatable, Codable {
    var id: UUID
    var title: String
    var body: String
    var updatedAt: Date
    var isPinned: Bool
    var tags: [String]
    var fileName: String

    init(
        id: UUID = UUID(),
        title: String,
        body: String,
        updatedAt: Date = Date(),
        isPinned: Bool = false,
        tags: [String] = [],
        fileName: String? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
        self.isPinned = isPinned
        self.tags = tags
        self.fileName = fileName ?? Self.makeFileName(from: title)
    }

    static func makeFileName(from title: String) -> String {
        let slug = title
            .lowercased()
            .replacingOccurrences(of: #"[^a-z0-9]+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let base = slug.isEmpty ? "cheatsheet" : slug
        return "\(base).md"
    }
}

private struct CheatsheetIndex: Codable {
    var sheets: [CheatsheetMeta]
}

private struct CheatsheetMeta: Codable {
    var id: UUID
    var title: String
    var updatedAt: Date
    var isPinned: Bool
    var tags: [String]
    var fileName: String
}

/// Markdown-file-backed cheatsheet library with starter sheets on first launch.
@MainActor
final class CheatsheetStore: ObservableObject {
    @Published private(set) var sheets: [Cheatsheet] = []
    @Published var selectedID: UUID?
    @Published var searchQuery: String = ""
    @Published private(set) var folderURL: URL

    private let indexURL: URL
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

    init(folderURL: URL? = nil) {
        let folder = folderURL ?? SettingsStore.defaultCheatsheetsFolder()
        self.folderURL = folder
        self.indexURL = folder.appendingPathComponent("index.json")
        load()
        if sheets.isEmpty {
            seedStartersIfNeeded()
        }
        if selectedID == nil {
            selectedID = orderedSheets.first?.id
        }
    }

    var selectedSheet: Cheatsheet? {
        guard let selectedID else { return orderedSheets.first }
        return sheets.first { $0.id == selectedID }
    }

    var orderedSheets: [Cheatsheet] {
        let pinned = sheets.filter(\.isPinned)
        let rest = sheets.filter { !$0.isPinned }
        let ordered = pinned + rest.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return ordered }
        return ordered.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.body.localizedCaseInsensitiveContains(query)
                || $0.tags.contains(where: { $0.localizedCaseInsensitiveContains(query) })
        }
    }

    func setFolder(_ url: URL) {
        folderURL = url
        load()
        if sheets.isEmpty {
            seedStartersIfNeeded()
        }
        selectedID = orderedSheets.first?.id
    }

    func select(_ id: UUID) {
        selectedID = id
    }

    @discardableResult
    func add(title: String, body: String = "", tags: [String] = []) -> Cheatsheet {
        var fileName = Cheatsheet.makeFileName(from: title)
        fileName = uniqueFileName(fileName)
        let sheet = Cheatsheet(title: title, body: body, tags: tags, fileName: fileName)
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

    func togglePin(_ id: UUID) {
        guard let index = sheets.firstIndex(where: { $0.id == id }) else { return }
        sheets[index].isPinned.toggle()
        save()
    }

    func setTags(_ tags: [String], for id: UUID) {
        guard let index = sheets.firstIndex(where: { $0.id == id }) else { return }
        sheets[index].tags = tags
        save()
    }

    func delete(_ id: UUID) {
        guard let index = sheets.firstIndex(where: { $0.id == id }) else { return }
        let fileName = sheets[index].fileName
        sheets.remove(at: index)
        let fileURL = folderURL.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: fileURL)
        if selectedID == id {
            selectedID = orderedSheets.first?.id
        }
        saveIndex()
    }

    func load() {
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        guard FileManager.default.fileExists(atPath: indexURL.path) else {
            // Migrate legacy single JSON if present, else scan .md files.
            if loadLegacyJSONIfPresent() { return }
            sheets = loadMarkdownFilesWithoutIndex()
            if !sheets.isEmpty {
                saveIndex()
            }
            return
        }

        do {
            let data = try Data(contentsOf: indexURL)
            let index = try decoder.decode(CheatsheetIndex.self, from: data)
            sheets = index.sheets.compactMap { meta in
                let fileURL = folderURL.appendingPathComponent(meta.fileName)
                let body = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
                return Cheatsheet(
                    id: meta.id,
                    title: meta.title,
                    body: body,
                    updatedAt: meta.updatedAt,
                    isPinned: meta.isPinned,
                    tags: meta.tags,
                    fileName: meta.fileName
                )
            }
        } catch {
            sheets = loadMarkdownFilesWithoutIndex()
        }
    }

    func save() {
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        for sheet in sheets {
            let fileURL = folderURL.appendingPathComponent(sheet.fileName)
            try? sheet.body.write(to: fileURL, atomically: true, encoding: .utf8)
        }
        saveIndex()
    }

    private func saveIndex() {
        let index = CheatsheetIndex(
            sheets: sheets.map {
                CheatsheetMeta(
                    id: $0.id,
                    title: $0.title,
                    updatedAt: $0.updatedAt,
                    isPinned: $0.isPinned,
                    tags: $0.tags,
                    fileName: $0.fileName
                )
            }
        )
        do {
            let data = try encoder.encode(index)
            try data.write(to: indexURL, options: [.atomic])
        } catch {
            // Index persistence failures are non-fatal.
        }
    }

    private func seedStartersIfNeeded() {
        let mdFiles = (try? FileManager.default.contentsOfDirectory(atPath: folderURL.path))?
            .filter { $0.hasSuffix(".md") } ?? []
        guard mdFiles.isEmpty else { return }

        for starter in Self.starterSheets() {
            _ = add(title: starter.title, body: starter.body, tags: starter.tags)
        }
    }

    private func uniqueFileName(_ desired: String) -> String {
        var candidate = desired
        var counter = 2
        let existing = Set(sheets.map(\.fileName))
        while existing.contains(candidate)
            || FileManager.default.fileExists(atPath: folderURL.appendingPathComponent(candidate).path) {
            let base = desired.replacingOccurrences(of: ".md", with: "")
            candidate = "\(base)-\(counter).md"
            counter += 1
        }
        return candidate
    }

    private func loadMarkdownFilesWithoutIndex() -> [Cheatsheet] {
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: folderURL.path) else {
            return []
        }
        return files.filter { $0.hasSuffix(".md") }.compactMap { name in
            let url = folderURL.appendingPathComponent(name)
            guard let body = try? String(contentsOf: url, encoding: .utf8) else { return nil }
            let title = name.replacingOccurrences(of: ".md", with: "")
                .replacingOccurrences(of: "-", with: " ")
                .capitalized
            return Cheatsheet(title: title, body: body, fileName: name)
        }
    }

    private func loadLegacyJSONIfPresent() -> Bool {
        let legacy = SettingsStore.applicationSupportDirectory()
            .appendingPathComponent("cheatsheets.json")
        guard FileManager.default.fileExists(atPath: legacy.path) else { return false }
        struct LegacySheet: Codable {
            var id: UUID
            var title: String
            var body: String
            var updatedAt: Date
        }
        do {
            let data = try Data(contentsOf: legacy)
            let legacySheets = try decoder.decode([LegacySheet].self, from: data)
            sheets = legacySheets.map {
                Cheatsheet(
                    id: $0.id,
                    title: $0.title,
                    body: $0.body,
                    updatedAt: $0.updatedAt
                )
            }
            save()
            return !sheets.isEmpty
        } catch {
            return false
        }
    }

    static func defaultFileURL() -> URL {
        // Kept for older tests that construct via fileURL; points at index.json.
        SettingsStore.defaultCheatsheetsFolder().appendingPathComponent("index.json")
    }

    static func starterSheets() -> [(title: String, body: String, tags: [String])] {
        [
            (
                title: "Git Quick Reference",
                body: """
                # Git Quick Reference

                Everyday commands for branching, staging, and history.

                ## Status & diff

                ```bash
                git status -sb
                git diff
                git diff --staged
                ```

                ## Commit

                ```bash
                git add -p
                git commit -m "message"
                git commit --amend --no-edit
                ```

                ## Branch

                ```bash
                git switch -c feature/name
                git switch main
                git branch -vv
                ```

                ## Sync

                ```bash
                git fetch --prune
                git pull --rebase
                git push -u origin HEAD
                ```
                """,
                tags: ["git"]
            ),
            (
                title: "macOS & Shell",
                body: """
                # macOS & Shell

                Fast paths for finding, networking, and process checks.

                ## Files

                ```bash
                open .
                pbcopy < file.txt
                pbpaste > out.txt
                mdls path/to/file
                ```

                ## Network

                ```bash
                dns-sd -B _http._tcp
                lsof -iTCP -sTCP:LISTEN -P
                curl -I https://example.com
                ```

                ## Processes

                ```bash
                ps aux | rg Systom
                kill -9 <pid>
                ```
                """,
                tags: ["macos", "shell"]
            ),
            (
                title: "JSON / jq Snippets",
                body: """
                # JSON / jq Snippets

                Handy transforms for payloads you stage in Systom.Text.

                ## Pretty / compact

                ```bash
                jq .
                jq -c .
                ```

                ## Keys & paths

                ```bash
                jq 'keys'
                jq '.items[] | .id'
                jq 'paths | join(".")'
                ```

                ## Filter

                ```bash
                jq '.[] | select(.active == true)'
                jq 'map({id, name})'
                ```
                """,
                tags: ["json", "jq"]
            )
        ]
    }
}
