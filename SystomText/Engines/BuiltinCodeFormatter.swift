#if canImport(SystomSyntax)
import SystomSyntax
#endif
import Foundation

/// Lightweight built-in formatters so Format works with zero external tools installed.
enum BuiltinCodeFormatter {
    static func format(_ text: String, language: SyntaxLanguage, indentWidth: Int = 2) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        switch language {
        case .javascript, .typescript, .cFamily, .go, .rust, .css:
            return formatCStyle(trimmed, indentWidth: indentWidth)
        case .python, .shell:
            return formatSemicolonScript(trimmed, indentWidth: indentWidth)
        case .json:
            return nil // handled by TextTransformEngine
        default:
            if looksLikeCStyle(trimmed) {
                return formatCStyle(trimmed, indentWidth: indentWidth)
            }
            return nil
        }
    }

    static func compact(_ text: String, language: SyntaxLanguage) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        switch language {
        case .javascript, .typescript, .cFamily, .go, .rust, .css:
            return compactCStyle(trimmed)
        case .python, .shell:
            return compactWhitespaceOutsideStrings(trimmed, joinWith: ";")
        default:
            if looksLikeCStyle(trimmed) {
                return compactCStyle(trimmed)
            }
            return compactWhitespaceOutsideStrings(trimmed, joinWith: " ")
        }
    }

    // MARK: - C-style (JS / TS / braces)

    static func formatCStyle(_ source: String, indentWidth: Int) -> String {
        let indentUnit = String(repeating: " ", count: max(2, indentWidth))
        var output = ""
        var indent = 0
        var i = source.startIndex
        var atLineStart = true
        var pendingSpace = false

        func writeIndent() {
            if atLineStart {
                output += String(repeating: indentUnit, count: max(0, indent))
                atLineStart = false
            }
        }

        func newline() {
            if !output.hasSuffix("\n") {
                output += "\n"
            }
            atLineStart = true
            pendingSpace = false
        }

        func write(_ ch: Character) {
            writeIndent()
            if pendingSpace, ch != " ", ch != "\n", ch != ";", ch != ",", ch != ")", ch != "]" {
                if !output.hasSuffix(" "), !output.hasSuffix("("), !output.hasSuffix("[") {
                    output += " "
                }
            }
            pendingSpace = false
            output.append(ch)
        }

        while i < source.endIndex {
            let ch = source[i]

            if ch == "/", let next = peek(source, after: i) {
                if next == "/" {
                    writeIndent()
                    while i < source.endIndex, source[i] != "\n" {
                        output.append(source[i])
                        i = source.index(after: i)
                    }
                    newline()
                    continue
                }
                if next == "*" {
                    writeIndent()
                    output.append(contentsOf: "/*")
                    i = source.index(i, offsetBy: 2)
                    while i < source.endIndex {
                        output.append(source[i])
                        if source[i] == "*", peek(source, after: i) == "/" {
                            i = source.index(after: i)
                            output.append(source[i])
                            i = source.index(after: i)
                            break
                        }
                        i = source.index(after: i)
                    }
                    continue
                }
            }

            if ch == "'" || ch == "\"" || ch == "`" {
                writeIndent()
                let (literal, nextIndex) = readStringLiteral(source, from: i, quote: ch)
                output += literal
                i = nextIndex
                continue
            }

            if ch == "/", looksLikeRegexLiteral(source, at: i) {
                writeIndent()
                let (literal, nextIndex) = readRegexLiteral(source, from: i)
                output += literal
                i = nextIndex
                continue
            }

            if ch.isWhitespace {
                if ch == "\n" {
                    // Collapse existing newlines; formatter owns layout.
                    i = source.index(after: i)
                    continue
                }
                pendingSpace = true
                i = source.index(after: i)
                continue
            }

            if ch == "{" {
                write("{")
                indent += 1
                newline()
                i = source.index(after: i)
                continue
            }

            if ch == "}" {
                indent = max(0, indent - 1)
                if !atLineStart { newline() }
                write("}")
                i = source.index(after: i)
                // `} else` / `} catch` stay on same conceptual block — newline after bare `}`
                if let next = nextSignificant(source, from: i),
                   next != ";", next != ",", next != ")", next != "]" {
                    if isElseOrCatch(source, from: i) {
                        pendingSpace = true
                    } else {
                        newline()
                    }
                } else if nextSignificant(source, from: i) == ";" {
                    // keep `};` together then newline after
                } else {
                    newline()
                }
                continue
            }

            if ch == ";" {
                write(";")
                newline()
                i = source.index(after: i)
                continue
            }

            if ch == "," {
                write(",")
                pendingSpace = true
                i = source.index(after: i)
                continue
            }

            // Arrow functions: ensure spacing around =>
            if ch == "=", peek(source, after: i) == ">" {
                writeIndent()
                if !output.hasSuffix(" "), !output.isEmpty, !output.hasSuffix("\n") {
                    output += " "
                }
                output += "=>"
                pendingSpace = true
                i = source.index(i, offsetBy: 2)
                continue
            }

            // Light spacing around bare `=` / `:` (not ==, ===, =>, !=, <=, >=)
            if ch == "=" || ch == ":" {
                let prev = output.last
                let next = peek(source, after: i)
                let partOfCompound = (prev == "=" || prev == "!" || prev == "<" || prev == ">")
                    || next == "=" || next == ">"
                if !partOfCompound {
                    writeIndent()
                    if let prev, !prev.isWhitespace, prev != "\n", prev != "(" {
                        output += " "
                    }
                    output.append(ch)
                    pendingSpace = true
                    i = source.index(after: i)
                    continue
                }
            }

            write(ch)
            i = source.index(after: i)
        }

        var result = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if !result.isEmpty, !result.hasSuffix("\n") {
            result += "\n"
        }
        return result
    }

    static func compactCStyle(_ source: String) -> String {
        compactWhitespaceOutsideStrings(source, joinWith: "")
    }

    // MARK: - Python / Shell semicolon scripts

    static func formatSemicolonScript(_ source: String, indentWidth: Int) -> String {
        // Prefer existing newlines; otherwise split on top-level semicolons.
        if source.contains("\n") {
            let indentUnit = String(repeating: " ", count: max(2, indentWidth))
            var depth = 0
            var lines: [String] = []
            for raw in source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    lines.append("")
                    continue
                }
                if trimmed.hasPrefix("}") || trimmed.hasPrefix("]") || trimmed.hasPrefix(")") {
                    depth = max(0, depth - 1)
                }
                lines.append(String(repeating: indentUnit, count: depth) + trimmed)
                let opens = trimmed.filter { "{[(".contains($0) }.count
                let closes = trimmed.filter { "}])".contains($0) }.count
                depth = max(0, depth + opens - closes)
            }
            var joined = lines.joined(separator: "\n")
            if !joined.hasSuffix("\n") { joined += "\n" }
            return joined
        }

        let parts = splitTopLevel(source, delimiter: ";")
        guard parts.count > 1 else { return source.hasSuffix("\n") ? source : source + "\n" }
        let indentUnit = String(repeating: " ", count: max(2, indentWidth))
        var depth = 0
        var lines: [String] = []
        for (index, part) in parts.enumerated() {
            let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if trimmed.hasPrefix("}") || trimmed.hasPrefix("]") {
                depth = max(0, depth - 1)
            }
            let suffix = index < parts.count - 1 || source.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix(";")
                ? ";"
                : ""
            lines.append(String(repeating: indentUnit, count: depth) + trimmed + suffix)
            let opens = trimmed.filter { "{[(".contains($0) }.count
            let closes = trimmed.filter { "}])".contains($0) }.count
            depth = max(0, depth + opens - closes)
            if trimmed.contains("{") { depth = max(depth, 1) }
        }
        var joined = lines.joined(separator: "\n")
        if !joined.hasSuffix("\n") { joined += "\n" }
        return joined
    }

    // MARK: - Helpers

    private static func looksLikeCStyle(_ text: String) -> Bool {
        text.contains("{") && text.contains("}") && (text.contains(";") || text.contains("=>"))
    }

    private static func peek(_ source: String, after index: String.Index) -> Character? {
        let next = source.index(after: index)
        guard next < source.endIndex else { return nil }
        return source[next]
    }

    private static func nextSignificant(_ source: String, from index: String.Index) -> Character? {
        var i = index
        while i < source.endIndex {
            if source[i].isWhitespace {
                i = source.index(after: i)
                continue
            }
            return source[i]
        }
        return nil
    }

    private static func isElseOrCatch(_ source: String, from index: String.Index) -> Bool {
        let rest = source[index...].trimmingCharacters(in: .whitespacesAndNewlines)
        return rest.hasPrefix("else") || rest.hasPrefix("catch") || rest.hasPrefix("finally")
            || rest.hasPrefix("while") || rest.hasPrefix("catch(")
    }

    private static func looksLikeRegexLiteral(_ source: String, at index: String.Index) -> Bool {
        // Heuristic: `/` after = ( [, : ! & | ? { ; or at start, not after identifier.
        var i = index
        guard i > source.startIndex else { return true }
        i = source.index(before: i)
        while i > source.startIndex, source[i].isWhitespace {
            i = source.index(before: i)
        }
        let prev = source[i]
        if prev.isLetter || prev.isNumber || prev == "_" || prev == ")" || prev == "]" || prev == "$" {
            return false
        }
        return true
    }

    private static func readStringLiteral(
        _ source: String,
        from start: String.Index,
        quote: Character
    ) -> (String, String.Index) {
        var i = source.index(after: start)
        var result = String(quote)
        while i < source.endIndex {
            let ch = source[i]
            result.append(ch)
            if ch == "\\", source.index(after: i) < source.endIndex {
                i = source.index(after: i)
                result.append(source[i])
                i = source.index(after: i)
                continue
            }
            if ch == quote {
                return (result, source.index(after: i))
            }
            // Template literal interpolation: skip ${...} roughly
            if quote == "`", ch == "$", peek(source, after: i) == "{" {
                i = source.index(after: i)
                result.append(source[i])
                i = source.index(after: i)
                var depth = 1
                while i < source.endIndex, depth > 0 {
                    result.append(source[i])
                    if source[i] == "{" { depth += 1 }
                    if source[i] == "}" { depth -= 1 }
                    i = source.index(after: i)
                }
                continue
            }
            i = source.index(after: i)
        }
        return (result, i)
    }

    private static func readRegexLiteral(
        _ source: String,
        from start: String.Index
    ) -> (String, String.Index) {
        var i = source.index(after: start)
        var result = "/"
        while i < source.endIndex {
            let ch = source[i]
            result.append(ch)
            if ch == "\\", source.index(after: i) < source.endIndex {
                i = source.index(after: i)
                result.append(source[i])
                i = source.index(after: i)
                continue
            }
            if ch == "/" {
                i = source.index(after: i)
                while i < source.endIndex, source[i].isLetter {
                    result.append(source[i])
                    i = source.index(after: i)
                }
                return (result, i)
            }
            i = source.index(after: i)
        }
        return (result, i)
    }

    private static func splitTopLevel(_ source: String, delimiter: Character) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        var i = source.startIndex
        while i < source.endIndex {
            let ch = source[i]
            if ch == "'" || ch == "\"" || ch == "`" {
                let (literal, next) = readStringLiteral(source, from: i, quote: ch)
                current += literal
                i = next
                continue
            }
            if ch == "(" || ch == "[" || ch == "{" { depth += 1 }
            if ch == ")" || ch == "]" || ch == "}" { depth = max(0, depth - 1) }
            if ch == delimiter, depth == 0 {
                parts.append(current)
                current = ""
                i = source.index(after: i)
                continue
            }
            current.append(ch)
            i = source.index(after: i)
        }
        parts.append(current)
        return parts
    }

    private static func compactWhitespaceOutsideStrings(_ source: String, joinWith: String) -> String {
        var result = ""
        var i = source.startIndex
        var pendingSpace = false
        while i < source.endIndex {
            let ch = source[i]
            if ch == "'" || ch == "\"" || ch == "`" {
                if pendingSpace, !joinWith.isEmpty, !result.isEmpty {
                    result += joinWith == "" ? "" : (joinWith == ";" ? "" : " ")
                }
                pendingSpace = false
                let (literal, next) = readStringLiteral(source, from: i, quote: ch)
                result += literal
                i = next
                continue
            }
            if ch == "/", looksLikeRegexLiteral(source, at: i) {
                pendingSpace = false
                let (literal, next) = readRegexLiteral(source, from: i)
                result += literal
                i = next
                continue
            }
            if ch.isWhitespace {
                pendingSpace = true
                i = source.index(after: i)
                continue
            }
            if pendingSpace {
                if joinWith == ";" {
                    // no extra spaces for JS compact; separators already in source
                } else if joinWith == "" {
                    // nothing
                } else if !result.isEmpty {
                    let last = result.last
                    if last != ";", last != "{", last != "(", ch != ";", ch != ")", ch != "," {
                        result += " "
                    }
                }
                pendingSpace = false
            }
            result.append(ch)
            i = source.index(after: i)
        }
        return result
    }
}
