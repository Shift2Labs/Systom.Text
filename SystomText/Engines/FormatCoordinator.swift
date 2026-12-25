#if canImport(SystomSyntax)
import SystomSyntax
#endif
import Foundation

/// Orchestrates Format / Compact across shell one-liners, built-ins, and CLI tools.
enum FormatCoordinator {
    struct Context: Equatable {
        var formatters: [CLIFormatter]
        var indentWidth: Int
        var allowExternal: Bool

        init(
            formatters: [CLIFormatter] = [],
            indentWidth: Int = 2,
            allowExternal: Bool = true
        ) {
            self.formatters = formatters
            self.indentWidth = indentWidth
            self.allowExternal = allowExternal
        }

        @MainActor
        static func from(settings: SettingsStore, formatters: FormatterStore) -> Context {
            Context(
                formatters: formatters.formatters,
                indentWidth: settings.indentWidth,
                allowExternal: true
            )
        }
    }

    static let unrecognizedMessage =
        "Couldn't detect a format — configure a CLI formatter in Settings"

    // MARK: - Format

    static func format(
        _ text: String,
        languageHint: SyntaxLanguage? = nil,
        context: Context = Context()
    ) throws -> TransformResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TextTransformError.emptyInput }

        // 1. Shell one-liner unwrap + format (dogfood path)
        if let shell = formatShellOneLiner(trimmed, context: context) {
            return shell
        }

        let language = languageHint
            ?? SyntaxLanguage.detect(fileName: nil, content: trimmed)

        // 2. Built-in JSON / XML / JWT / URL / Base64 via ContentDetector
        // Surface parse errors instead of silently falling through.
        if let builtin = try formatDetectedContent(trimmed) {
            return builtin
        }

        // 3. External CLI for resolved language
        if context.allowExternal,
           let external = tryExternalFormat(trimmed, language: language, context: context) {
            return external
        }

        // 4. Built-in lightweight code formatter
        if let code = BuiltinCodeFormatter.format(
            trimmed,
            language: language,
            indentWidth: context.indentWidth
        ), code != trimmed, code.trimmingCharacters(in: .whitespacesAndNewlines) != trimmed {
            return TransformResult(output: code, message: "Formatted \(language.displayName)")
        }

        throw TextTransformError.unrecognizedFormat(unrecognizedMessage)
    }

    // MARK: - Compact

    static func compact(
        _ text: String,
        languageHint: SyntaxLanguage? = nil,
        context: Context = Context()
    ) throws -> TransformResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TextTransformError.emptyInput }

        if let shell = ShellOneLinerTransform.compact(trimmed) {
            return TransformResult(output: shell.output, message: shell.message)
        }

        let kind = ContentDetector.detect(trimmed)
        switch kind {
        case .json:
            return try TextTransformEngine.jsonMinify(trimmed)
        case .xml:
            return try TextTransformEngine.xmlMinify(trimmed)
        default:
            break
        }

        let language = languageHint
            ?? SyntaxLanguage.detect(fileName: nil, content: trimmed)
        if let compacted = BuiltinCodeFormatter.compact(trimmed, language: language),
           compacted != trimmed {
            return TransformResult(output: compacted, message: "Compacted \(language.displayName)")
        }

        throw TextTransformError.unrecognizedFormat(
            "Couldn't compact — not a shell one-liner, JSON, or XML"
        )
    }

    // MARK: - Internals

    private static func formatShellOneLiner(
        _ text: String,
        context: Context
    ) -> TransformResult? {
        ShellOneLinerTransform.format(text, indentWidth: context.indentWidth) { body, language in
            if context.allowExternal,
               let external = try? tryExternalFormatValue(
                body,
                language: language,
                context: context,
                fileName: defaultFileName(for: language)
               ) {
                return external
            }
            return BuiltinCodeFormatter.format(
                body,
                language: language,
                indentWidth: context.indentWidth
            )
        }.map { TransformResult(output: $0.output, message: $0.message) }
    }

    private static func formatDetectedContent(_ text: String) throws -> TransformResult? {
        let kind = ContentDetector.detect(text)
        switch kind {
        case .json:
            return try TextTransformEngine.jsonPretty(text, spaces: 2, sortedKeys: true)
        case .xml:
            return try TextTransformEngine.xmlPretty(text)
        case .jwt:
            return try TextTransformEngine.jwtDecode(text)
        case .url:
            if text.contains("%") {
                return try TextTransformEngine.urlDecode(text)
            }
            return nil
        case .base64:
            // Only auto-decode when it clearly isn't source code.
            if SyntaxLanguage.detect(content: text) == nil {
                return try TextTransformEngine.base64Decode(text)
            }
            return nil
        default:
            return nil
        }
    }

    private static func tryExternalFormat(
        _ text: String,
        language: SyntaxLanguage,
        context: Context
    ) -> TransformResult? {
        guard let output = try? tryExternalFormatValue(
            text,
            language: language,
            context: context,
            fileName: defaultFileName(for: language)
        ) else {
            return nil
        }
        return TransformResult(output: output, message: "Formatted with CLI (\(language.displayName))")
    }

    private static func tryExternalFormatValue(
        _ text: String,
        language: SyntaxLanguage,
        context: Context,
        fileName: String
    ) throws -> String {
        let candidates = context.formatters.filter {
            $0.enabled && $0.kind == .command && $0.matchesLanguage(language)
        }
        var lastError: Error?
        for formatter in candidates {
            do {
                return try CLIFormatterRunner.format(
                    text,
                    using: formatter,
                    fileName: fileName
                )
            } catch {
                lastError = error
                continue
            }
        }
        if let lastError { throw lastError }
        throw TextTransformError.unrecognizedFormat(unrecognizedMessage)
    }

    private static func defaultFileName(for language: SyntaxLanguage) -> String {
        switch language {
        case .javascript: return "stdin.js"
        case .typescript: return "stdin.ts"
        case .json: return "stdin.json"
        case .python: return "stdin.py"
        case .shell: return "stdin.sh"
        case .swift: return "stdin.swift"
        case .css: return "stdin.css"
        case .markdown: return "stdin.md"
        case .yaml: return "stdin.yaml"
        case .xml: return "stdin.xml"
        default: return "stdin.txt"
        }
    }
}
