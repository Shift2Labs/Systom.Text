#if canImport(SystomSyntax)
import SystomSyntax
#endif
import Foundation

/// How a CLI / built-in formatter produces pretty-printed text.
enum CLIFormatterKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case builtin
    /// Shell command: text on stdin → formatted text on stdout.
    case command

    var id: String { rawValue }

    var title: String {
        switch self {
        case .builtin: return "Built-in"
        case .command: return "Command (stdin → stdout)"
        }
    }
}

/// First-class formatter: optional CLI tool or built-in engine association.
struct CLIFormatter: Identifiable, Codable, Equatable, Hashable, Sendable {
    var id: UUID
    var name: String
    var kind: CLIFormatterKind
    /// Used when `kind == .command`. `{path}` / `{file}` substituted with a path hint.
    var command: String
    /// Languages this formatter applies to (empty = any / heuristic).
    var languages: [SyntaxLanguage]
    /// Optional regexes matched against a pseudo file name for association.
    var matchPatterns: [String]
    var enabled: Bool
    var isBuiltin: Bool

    init(
        id: UUID = UUID(),
        name: String,
        kind: CLIFormatterKind,
        command: String = "",
        languages: [SyntaxLanguage] = [],
        matchPatterns: [String] = [],
        enabled: Bool = true,
        isBuiltin: Bool = false
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.command = command
        self.languages = languages
        self.matchPatterns = matchPatterns
        self.enabled = enabled
        self.isBuiltin = isBuiltin
    }

    static let jsonID = UUID(uuidString: "10000000-0000-4000-8000-000000000001")!
    static let xmlID = UUID(uuidString: "10000000-0000-4000-8000-000000000002")!
    static let prettierID = UUID(uuidString: "10000000-0000-4000-8000-000000000010")!
    static let jqID = UUID(uuidString: "10000000-0000-4000-8000-000000000011")!
    static let swiftFormatID = UUID(uuidString: "10000000-0000-4000-8000-000000000012")!
    static let shfmtID = UUID(uuidString: "10000000-0000-4000-8000-000000000013")!
    static let ruffID = UUID(uuidString: "10000000-0000-4000-8000-000000000014")!

    static let builtins: [CLIFormatter] = [
        CLIFormatter(
            id: jsonID,
            name: "JSON (built-in)",
            kind: .builtin,
            languages: [.json],
            matchPatterns: [#"(?i)\.jsonc?$"#],
            isBuiltin: true
        ),
        CLIFormatter(
            id: xmlID,
            name: "XML (built-in)",
            kind: .builtin,
            languages: [.xml],
            matchPatterns: [#"(?i)\.(xml|plist|svg|html?)$"#],
            isBuiltin: true
        )
    ]

    /// Detectable CLI tools offered by “Auto-detect installed tools”.
    static let detectableTools: [CLIFormatter] = [
        CLIFormatter(
            id: prettierID,
            name: "Prettier",
            kind: .command,
            command: "prettier --stdin-filepath {file}",
            languages: [.javascript, .typescript, .json, .css, .markdown, .yaml],
            matchPatterns: [
                #"(?i)\.(js|mjs|cjs|jsx|ts|tsx|json|css|scss|md|ya?ml)$"#
            ]
        ),
        CLIFormatter(
            id: jqID,
            name: "jq",
            kind: .command,
            command: "jq .",
            languages: [.json],
            matchPatterns: [#"(?i)\.json$"#]
        ),
        CLIFormatter(
            id: swiftFormatID,
            name: "swift-format",
            kind: .command,
            command: "swift-format format --stdin-filename {file}",
            languages: [.swift],
            matchPatterns: [#"(?i)\.swift$"#]
        ),
        CLIFormatter(
            id: shfmtID,
            name: "shfmt",
            kind: .command,
            command: "shfmt -i 2 -bn -ci",
            languages: [.shell],
            matchPatterns: [#"(?i)\.(sh|bash|zsh)$"#]
        ),
        CLIFormatter(
            id: ruffID,
            name: "Ruff",
            kind: .command,
            command: "ruff format -",
            languages: [.python],
            matchPatterns: [#"(?i)\.py$"#]
        )
    ]

    static func makeEmptyCommand() -> CLIFormatter {
        CLIFormatter(
            name: "Custom",
            kind: .command,
            command: "cat",
            languages: [],
            matchPatterns: []
        )
    }

    func matchesLanguage(_ language: SyntaxLanguage) -> Bool {
        languages.isEmpty || languages.contains(language)
    }

    func matchesFileName(_ fileName: String) -> Bool {
        guard !matchPatterns.isEmpty else { return false }
        for pattern in matchPatterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(fileName.startIndex..<fileName.endIndex, in: fileName)
            if regex.firstMatch(in: fileName, range: range) != nil {
                return true
            }
        }
        return false
    }

    func resolvedCommand(for path: String) -> String {
        command
            .replacingOccurrences(of: "{path}", with: path)
            .replacingOccurrences(of: "{file}", with: path)
    }

    /// Binary name used for PATH detection (first token of command).
    var executableName: String {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = trimmed.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
        return (token as NSString).lastPathComponent
    }
}
