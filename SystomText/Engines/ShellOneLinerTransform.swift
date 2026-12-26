#if canImport(SystomSyntax)
import SystomSyntax
#endif
import Foundation

/// Unwrap / format / compact shell eval one-liners (`node -e`, `python3 -c`, …).
enum ShellOneLinerTransform {
    struct Result: Equatable {
        let output: String
        let message: String
    }

    /// Format a shell one-liner into a readable multi-line command, or return nil if not applicable.
    static func format(
        _ text: String,
        indentWidth: Int = 2,
        bodyFormatter: ((String, SyntaxLanguage) -> String?)? = nil
    ) -> Result? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let oneLiner = ShellOneLiner.parse(trimmed) else { return nil }

        let formattedBody: String
        if let custom = bodyFormatter?(oneLiner.body, oneLiner.embeddedLanguage) {
            formattedBody = custom
        } else if let builtin = BuiltinCodeFormatter.format(
            oneLiner.body,
            language: oneLiner.embeddedLanguage,
            indentWidth: indentWidth
        ) {
            formattedBody = builtin
        } else {
            formattedBody = oneLiner.body.trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
        }

        let wrapped = wrap(oneLiner: oneLiner, body: formattedBody, multiline: true)
        return Result(
            output: wrapped,
            message: "Formatted \(oneLiner.interpreter) \(flagLabel(oneLiner)) one-liner"
        )
    }

    /// Collapse a (possibly multi-line) shell one-liner back to a single pasteable line.
    static func compact(
        _ text: String,
        bodyCompactor: ((String, SyntaxLanguage) -> String?)? = nil
    ) -> Result? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let oneLiner = ShellOneLiner.parse(trimmed) else { return nil }

        let compactedBody: String
        if let custom = bodyCompactor?(oneLiner.body, oneLiner.embeddedLanguage) {
            compactedBody = custom
        } else if let builtin = BuiltinCodeFormatter.compact(
            oneLiner.body,
            language: oneLiner.embeddedLanguage
        ) {
            compactedBody = builtin
        } else {
            compactedBody = oneLiner.body
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }

        let wrapped = wrap(oneLiner: oneLiner, body: compactedBody, multiline: false)
        return Result(
            output: wrapped,
            message: "Compacted \(oneLiner.interpreter) \(flagLabel(oneLiner)) one-liner"
        )
    }

    static func isOneLiner(_ text: String) -> Bool {
        ShellOneLiner.parse(text.trimmingCharacters(in: .whitespacesAndNewlines)) != nil
    }

    // MARK: - Wrapping / quoting

    static func wrap(oneLiner: ShellOneLiner, body: String, multiline: Bool) -> String {
        let prefix: String
        if oneLiner.flag.isEmpty {
            prefix = oneLiner.interpreter
        } else {
            prefix = "\(oneLiner.interpreter) \(oneLiner.flag)"
        }

        if multiline {
            let cleaned = body.trimmingCharacters(in: .newlines)
            let quotedBody = quoteForShell(cleaned, quote: oneLiner.quoteChar)
            // Keep opening quote on the command line; body + closing quote follow.
            return "\(prefix) \(oneLiner.quoteChar)\n\(quotedBody)\n\(oneLiner.quoteChar)\n"
        }

        let single = body
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let quotedBody = quoteForShell(single, quote: oneLiner.quoteChar)
        return "\(prefix) \(oneLiner.quoteChar)\(quotedBody)\(oneLiner.quoteChar)"
    }

    /// Escape a body for inclusion inside shell quotes of `quote`.
    static func quoteForShell(_ body: String, quote: Character) -> String {
        if quote == "'" {
            // POSIX: end quote, escaped quote, reopen — '\'' 
            return body.replacingOccurrences(of: "'", with: "'\\''")
        }
        // Double-quoted: escape \, ", $, `
        var result = ""
        for ch in body {
            switch ch {
            case "\\", "\"", "$", "`":
                result.append("\\")
                result.append(ch)
            default:
                result.append(ch)
            }
        }
        return result
    }

    private static func flagLabel(_ oneLiner: ShellOneLiner) -> String {
        oneLiner.flag.isEmpty ? "filter" : oneLiner.flag
    }
}
