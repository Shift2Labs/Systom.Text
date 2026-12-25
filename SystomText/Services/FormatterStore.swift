#if canImport(SystomSyntax)
import SystomSyntax
#endif
import Combine
import Foundation

/// Persisted CLI / built-in formatter list (Application Support JSON).
@MainActor
final class FormatterStore: ObservableObject {
    @Published var formatters: [CLIFormatter] {
        didSet { save() }
    }

    @Published var lastError: String?
    @Published var detectionMessage: String?

    private let fileURL: URL
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()
    private let decoder = JSONDecoder()

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            self.fileURL = Self.defaultFileURL()
        }

        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? decoder.decode([CLIFormatter].self, from: data) {
            formatters = Self.mergingBuiltins(into: decoded)
        } else {
            formatters = CLIFormatter.builtins
        }
        save()
    }

    func formatter(id: UUID) -> CLIFormatter? {
        formatters.first { $0.id == id }
    }

    func add(_ formatter: CLIFormatter = CLIFormatter.makeEmptyCommand()) {
        var copy = formatter
        if copy.isBuiltin { copy.isBuiltin = false }
        if CLIFormatter.builtins.contains(where: { $0.id == copy.id }) {
            copy.id = UUID()
        }
        formatters.append(copy)
    }

    func update(_ formatter: CLIFormatter) {
        guard let index = formatters.firstIndex(where: { $0.id == formatter.id }) else { return }
        var next = formatter
        if formatters[index].isBuiltin {
            next.isBuiltin = true
            next.id = formatters[index].id
            next.kind = formatters[index].kind
        }
        formatters[index] = next
    }

    func remove(id: UUID) {
        formatters.removeAll { $0.id == id && !$0.isBuiltin }
    }

    func move(id: UUID, direction: Int) {
        guard let index = formatters.firstIndex(where: { $0.id == id }) else { return }
        let newIndex = index + direction
        guard formatters.indices.contains(newIndex) else { return }
        formatters.move(
            fromOffsets: IndexSet(integer: index),
            toOffset: direction > 0 ? newIndex + 1 : newIndex
        )
    }

    /// Enabled formatters that claim `language` (list order).
    func matchingFormatters(for language: SyntaxLanguage) -> [CLIFormatter] {
        formatters.filter { $0.enabled && $0.matchesLanguage(language) }
    }

    /// One-click detection of prettier / jq / swift-format / shfmt / ruff.
    func autoDetectInstalledTools() {
        let found = CLIFormatterRunner.detectInstalledTools()
        var added = 0
        for tool in found {
            if formatters.contains(where: {
                $0.id == tool.id || $0.executableName == tool.executableName
            }) {
                // Re-enable if previously disabled.
                if let index = formatters.firstIndex(where: { $0.id == tool.id || $0.executableName == tool.executableName }) {
                    if !formatters[index].enabled {
                        formatters[index].enabled = true
                        added += 1
                    }
                }
                continue
            }
            formatters.append(tool)
            added += 1
        }
        if added == 0 {
            detectionMessage = found.isEmpty
                ? "No known CLI formatters found on PATH"
                : "Detected tools already configured"
        } else {
            detectionMessage = "Added/enabled \(added) formatter(s)"
        }
    }

    private static func mergingBuiltins(into saved: [CLIFormatter]) -> [CLIFormatter] {
        var byID = Dictionary(uniqueKeysWithValues: saved.map { ($0.id, $0) })
        for builtin in CLIFormatter.builtins {
            if var existing = byID[builtin.id] {
                existing.isBuiltin = true
                existing.kind = builtin.kind
                if existing.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    existing.name = builtin.name
                }
                if existing.languages.isEmpty {
                    existing.languages = builtin.languages
                }
                byID[builtin.id] = existing
            } else {
                byID[builtin.id] = builtin
            }
        }
        var ordered: [CLIFormatter] = []
        var seen = Set<UUID>()
        for item in saved {
            if let value = byID[item.id] {
                ordered.append(value)
                seen.insert(item.id)
            }
        }
        for builtin in CLIFormatter.builtins where !seen.contains(builtin.id) {
            ordered.insert(builtin, at: 0)
        }
        return ordered
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(formatters)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            lastError = "Failed to save formatters: \(error.localizedDescription)"
        }
    }

    static func defaultFileURL() -> URL {
        SettingsStore.applicationSupportDirectory()
            .appendingPathComponent("formatters.json")
    }
}
