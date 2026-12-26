import CryptoKit
import Foundation

/// Catalog of pure-Swift text transforms used by the palette and toolbars.
enum TextTransformID: String, CaseIterable, Identifiable, Codable {
    case jsonPretty2
    case jsonPretty4
    case jsonPrettySorted
    case jsonMinify
    case jsonValidate
    case jsonEscape
    case jsonUnescape
    case base64Encode
    case base64Decode
    case urlEncode
    case urlDecode
    case jwtDecode
    case xmlPretty
    case xmlMinify
    case sortLinesAsc
    case sortLinesDesc
    case dedupeLines
    case trimWhitespace
    case removeBlankLines
    case numberLines
    case joinComma
    case joinSpace
    case splitComma
    case camelCase
    case snakeCase
    case kebabCase
    case upperCase
    case lowerCase
    case titleCase
    case sha256
    case extractURLs
    case extractEmails
    case countSummary
    case autoFormat
    case autoCompact

    var id: String { rawValue }

    var title: String {
        switch self {
        case .jsonPretty2: return "JSON Pretty (2-space)"
        case .jsonPretty4: return "JSON Pretty (4-space)"
        case .jsonPrettySorted: return "JSON Pretty (sorted keys)"
        case .jsonMinify: return "JSON Minify"
        case .jsonValidate: return "JSON Validate"
        case .jsonEscape: return "Escape as JSON String"
        case .jsonUnescape: return "Unescape JSON String"
        case .base64Encode: return "Base64 Encode"
        case .base64Decode: return "Base64 Decode"
        case .urlEncode: return "URL Encode"
        case .urlDecode: return "URL Decode"
        case .jwtDecode: return "Decode JWT"
        case .xmlPretty: return "XML Pretty Print"
        case .xmlMinify: return "XML Minify"
        case .sortLinesAsc: return "Sort Lines A→Z"
        case .sortLinesDesc: return "Sort Lines Z→A"
        case .dedupeLines: return "Deduplicate Lines"
        case .trimWhitespace: return "Trim Whitespace"
        case .removeBlankLines: return "Remove Blank Lines"
        case .numberLines: return "Number Lines"
        case .joinComma: return "Join Lines (comma)"
        case .joinSpace: return "Join Lines (space)"
        case .splitComma: return "Split on Comma to Lines"
        case .camelCase: return "camelCase"
        case .snakeCase: return "snake_case"
        case .kebabCase: return "kebab-case"
        case .upperCase: return "UPPERCASE"
        case .lowerCase: return "lowercase"
        case .titleCase: return "Title Case"
        case .sha256: return "SHA-256 Hash"
        case .extractURLs: return "Extract URLs"
        case .extractEmails: return "Extract Emails"
        case .countSummary: return "Word / Line / Key Count"
        case .autoFormat: return "Format"
        case .autoCompact: return "Compact / Minify"
        }
    }

    var keywords: [String] {
        switch self {
        case .jsonPretty2, .jsonPretty4, .jsonPrettySorted:
            return ["json", "pretty", "format", "indent"]
        case .jsonMinify: return ["json", "minify", "compact"]
        case .jsonValidate: return ["json", "validate", "check"]
        case .jsonEscape, .jsonUnescape: return ["json", "escape", "string"]
        case .base64Encode, .base64Decode: return ["base64", "encode", "decode"]
        case .urlEncode, .urlDecode: return ["url", "percent", "encode", "decode"]
        case .jwtDecode: return ["jwt", "token", "decode", "exp", "iat"]
        case .xmlPretty, .xmlMinify: return ["xml", "pretty", "minify"]
        case .sortLinesAsc, .sortLinesDesc: return ["sort", "lines"]
        case .dedupeLines: return ["dedupe", "unique", "lines"]
        case .trimWhitespace: return ["trim", "whitespace"]
        case .removeBlankLines: return ["blank", "empty", "lines"]
        case .numberLines: return ["number", "lines"]
        case .joinComma, .joinSpace, .splitComma: return ["join", "split", "comma"]
        case .camelCase, .snakeCase, .kebabCase, .upperCase, .lowerCase, .titleCase:
            return ["case", "identifier"]
        case .sha256: return ["hash", "sha", "sha256"]
        case .extractURLs: return ["url", "extract"]
        case .extractEmails: return ["email", "extract"]
        case .countSummary: return ["count", "stats", "words"]
        case .autoFormat: return ["auto", "smart", "format", "shell", "node", "prettier"]
        case .autoCompact: return ["compact", "minify", "shell", "one-liner"]
        }
    }

    var category: String {
        switch self {
        case .jsonPretty2, .jsonPretty4, .jsonPrettySorted, .jsonMinify, .jsonValidate,
             .jsonEscape, .jsonUnescape:
            return "JSON"
        case .base64Encode, .base64Decode, .urlEncode, .urlDecode, .jwtDecode:
            return "Encoding / Web"
        case .xmlPretty, .xmlMinify:
            return "XML"
        case .sortLinesAsc, .sortLinesDesc, .dedupeLines, .trimWhitespace, .removeBlankLines,
             .numberLines, .joinComma, .joinSpace, .splitComma:
            return "Lines & Cleanup"
        case .camelCase, .snakeCase, .kebabCase, .upperCase, .lowerCase, .titleCase:
            return "Case / Identifiers"
        case .sha256, .extractURLs, .extractEmails, .countSummary, .autoFormat, .autoCompact:
            return "Hashing / Utility"
        }
    }
}

struct TransformResult: Equatable {
    let output: String
    let message: String?
}

enum TextTransformError: Error, Equatable, LocalizedError {
    case emptyInput
    case invalidJSON(String)
    case invalidBase64
    case invalidJWT(String)
    case invalidXML(String)
    case invalidURLEncoding
    case unsupported
    case unrecognizedFormat(String)

    var errorDescription: String? {
        switch self {
        case .emptyInput: return "Nothing to transform"
        case .invalidJSON(let detail): return "Invalid JSON: \(detail)"
        case .invalidBase64: return "Invalid Base64"
        case .invalidJWT(let detail): return "Invalid JWT: \(detail)"
        case .invalidXML(let detail): return "Invalid XML: \(detail)"
        case .invalidURLEncoding: return "Could not URL-decode text"
        case .unsupported: return "Unsupported transform"
        case .unrecognizedFormat(let detail): return detail
        }
    }
}

enum TextTransformEngine {
    static func apply(_ id: TextTransformID, to text: String) throws -> TransformResult {
        switch id {
        case .jsonPretty2: return try jsonPretty(text, spaces: 2, sortedKeys: false)
        case .jsonPretty4: return try jsonPretty(text, spaces: 4, sortedKeys: false)
        case .jsonPrettySorted: return try jsonPretty(text, spaces: 2, sortedKeys: true)
        case .jsonMinify: return try jsonMinify(text)
        case .jsonValidate: return try jsonValidate(text)
        case .jsonEscape: return TransformResult(output: jsonEscape(text), message: nil)
        case .jsonUnescape: return try jsonUnescape(text)
        case .base64Encode: return TransformResult(output: base64Encode(text), message: nil)
        case .base64Decode: return try base64Decode(text)
        case .urlEncode: return TransformResult(output: urlEncode(text), message: nil)
        case .urlDecode: return try urlDecode(text)
        case .jwtDecode: return try jwtDecode(text)
        case .xmlPretty: return try xmlPretty(text)
        case .xmlMinify: return try xmlMinify(text)
        case .sortLinesAsc: return TransformResult(output: sortLines(text, ascending: true), message: nil)
        case .sortLinesDesc: return TransformResult(output: sortLines(text, ascending: false), message: nil)
        case .dedupeLines: return TransformResult(output: dedupeLines(text), message: nil)
        case .trimWhitespace: return TransformResult(output: trimWhitespace(text), message: nil)
        case .removeBlankLines: return TransformResult(output: removeBlankLines(text), message: nil)
        case .numberLines: return TransformResult(output: numberLines(text), message: nil)
        case .joinComma: return TransformResult(output: joinLines(text, separator: ", "), message: nil)
        case .joinSpace: return TransformResult(output: joinLines(text, separator: " "), message: nil)
        case .splitComma: return TransformResult(output: splitCommaToLines(text), message: nil)
        case .camelCase: return TransformResult(output: toCamelCase(text), message: nil)
        case .snakeCase: return TransformResult(output: toSnakeCase(text), message: nil)
        case .kebabCase: return TransformResult(output: toKebabCase(text), message: nil)
        case .upperCase: return TransformResult(output: text.uppercased(), message: nil)
        case .lowerCase: return TransformResult(output: text.lowercased(), message: nil)
        case .titleCase: return TransformResult(output: toTitleCase(text), message: nil)
        case .sha256: return TransformResult(output: sha256(text), message: nil)
        case .extractURLs: return TransformResult(output: extractURLs(text), message: nil)
        case .extractEmails: return TransformResult(output: extractEmails(text), message: nil)
        case .countSummary: return TransformResult(output: countSummary(text), message: nil)
        case .autoFormat: return try FormatCoordinator.format(text)
        case .autoCompact: return try FormatCoordinator.compact(text)
        }
    }

    /// Format with configured CLI formatters + indent preference.
    static func apply(
        _ id: TextTransformID,
        to text: String,
        context: FormatCoordinator.Context
    ) throws -> TransformResult {
        switch id {
        case .autoFormat:
            return try FormatCoordinator.format(text, context: context)
        case .autoCompact:
            return try FormatCoordinator.compact(text, context: context)
        default:
            return try apply(id, to: text)
        }
    }

    static func fuzzyMatches(query: String) -> [TextTransformID] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return TextTransformID.allCases }
        return TextTransformID.allCases.filter { id in
            let haystack = ([id.title, id.category] + id.keywords).joined(separator: " ").lowercased()
            if haystack.contains(q) { return true }
            return fuzzyScore(needle: q, haystack: haystack) > 0
        }
        .sorted { lhs, rhs in
            fuzzyScore(needle: q, haystack: (lhs.title + " " + lhs.keywords.joined()).lowercased())
                > fuzzyScore(needle: q, haystack: (rhs.title + " " + rhs.keywords.joined()).lowercased())
        }
    }

    // MARK: - JSON

    static func jsonPretty(_ text: String, spaces: Int, sortedKeys: Bool) throws -> TransformResult {
        let object = try parseJSON(text)
        var options: JSONSerialization.WritingOptions = [.prettyPrinted, .withoutEscapingSlashes, .fragmentsAllowed]
        if sortedKeys { options.insert(.sortedKeys) }
        let data = try serializeJSON(object, options: options)
        var result = String(data: data, encoding: .utf8) ?? ""
        if spaces == 4 {
            result = expandIndent(result, from: 2, to: 4)
        }
        if !result.hasSuffix("\n") { result += "\n" }
        return TransformResult(output: result, message: nil)
    }

    static func jsonMinify(_ text: String) throws -> TransformResult {
        let object = try parseJSON(text)
        let data = try serializeJSON(
            object,
            options: [.sortedKeys, .withoutEscapingSlashes, .fragmentsAllowed]
        )
        guard let result = String(data: data, encoding: .utf8) else {
            throw TextTransformError.invalidJSON("Could not encode")
        }
        return TransformResult(output: result, message: nil)
    }

    static func jsonValidate(_ text: String) throws -> TransformResult {
        _ = try parseJSON(text)
        return TransformResult(output: text, message: "Valid JSON")
    }

    static func jsonEscape(_ text: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: text, options: [.fragmentsAllowed])
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? text
    }

    static func jsonUnescape(_ text: String) throws -> TransformResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = trimmed.data(using: .utf8) else {
            throw TextTransformError.invalidJSON("Not UTF-8")
        }
        do {
            let value = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            if let string = value as? String {
                return TransformResult(output: string, message: nil)
            }
            throw TextTransformError.invalidJSON("Expected a JSON string")
        } catch let error as TextTransformError {
            throw error
        } catch {
            throw TextTransformError.invalidJSON(error.localizedDescription)
        }
    }

    // MARK: - Encoding

    static func base64Encode(_ text: String) -> String {
        Data(text.utf8).base64EncodedString()
    }

    static func base64Decode(_ text: String) throws -> TransformResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = Data(base64Encoded: trimmed),
              let decoded = String(data: data, encoding: .utf8) else {
            throw TextTransformError.invalidBase64
        }
        return TransformResult(output: decoded, message: nil)
    }

    static func urlEncode(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
    }

    static func urlDecode(_ text: String) throws -> TransformResult {
        guard let decoded = text.removingPercentEncoding else {
            throw TextTransformError.invalidURLEncoding
        }
        return TransformResult(output: decoded, message: nil)
    }

    static func jwtDecode(_ text: String) throws -> TransformResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 3 else {
            throw TextTransformError.invalidJWT("Expected three dot-separated segments")
        }
        guard let headerData = ContentDetector.base64URLDecode(parts[0]),
              let payloadData = ContentDetector.base64URLDecode(parts[1]) else {
            throw TextTransformError.invalidJWT("Segments are not valid Base64URL")
        }

        let headerJSON = try prettyJSONData(headerData)
        var payloadJSON = try prettyJSONData(payloadData)
        if let payloadObject = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any] {
            let notes = jwtTimestampNotes(payloadObject)
            if !notes.isEmpty {
                payloadJSON += "\n\n# Timestamps\n" + notes.joined(separator: "\n")
            }
        }

        let output = """
        // Header
        \(headerJSON)

        // Payload
        \(payloadJSON)
        """
        return TransformResult(output: output, message: "JWT decoded (signature not verified)")
    }

    // MARK: - XML

    static func xmlPretty(_ text: String) throws -> TransformResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TextTransformError.emptyInput }
        guard ContentDetector.looksLikeXML(trimmed) else {
            throw TextTransformError.invalidXML("Does not look like XML")
        }
        return TransformResult(output: prettyPrintXML(trimmed) + "\n", message: nil)
    }

    static func xmlMinify(_ text: String) throws -> TransformResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TextTransformError.emptyInput }
        let minified = trimmed
            .replacingOccurrences(of: #">\s+<"#, with: "><", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return TransformResult(output: minified, message: nil)
    }

    // MARK: - Lines

    static func sortLines(_ text: String, ascending: Bool) -> String {
        let lines = text.components(separatedBy: "\n")
        let sorted = ascending ? lines.sorted() : lines.sorted(by: >)
        return sorted.joined(separator: "\n")
    }

    static func dedupeLines(_ text: String) -> String {
        var seen = Set<String>()
        var result: [String] = []
        for line in text.components(separatedBy: "\n") {
            if seen.insert(line).inserted {
                result.append(line)
            }
        }
        return result.joined(separator: "\n")
    }

    static func trimWhitespace(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func removeBlankLines(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n")
    }

    static func numberLines(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        let width = max(2, String(lines.count).count)
        return lines.enumerated().map { index, line in
            let number = String(index + 1).padding(toLength: width, withPad: " ", startingAt: 0)
            return "\(number)  \(line)"
        }.joined(separator: "\n")
    }

    static func joinLines(_ text: String, separator: String) -> String {
        text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: separator)
    }

    static func splitCommaToLines(_ text: String) -> String {
        text.split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .joined(separator: "\n")
    }

    // MARK: - Case

    static func toCamelCase(_ text: String) -> String {
        let parts = identifierParts(text)
        guard let first = parts.first else { return "" }
        let rest = parts.dropFirst().map { $0.capitalized }
        return first.lowercased() + rest.joined()
    }

    static func toSnakeCase(_ text: String) -> String {
        identifierParts(text).map { $0.lowercased() }.joined(separator: "_")
    }

    static func toKebabCase(_ text: String) -> String {
        identifierParts(text).map { $0.lowercased() }.joined(separator: "-")
    }

    static func toTitleCase(_ text: String) -> String {
        text.lowercased().split(separator: " ").map { $0.capitalized }.joined(separator: " ")
    }

    // MARK: - Utility

    static func sha256(_ text: String) -> String {
        let digest = SHA256.hash(data: Data(text.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func extractURLs(_ text: String) -> String {
        let pattern = #"https?://[^\s<>"']+"#
        return matches(pattern: pattern, in: text).joined(separator: "\n")
    }

    static func extractEmails(_ text: String) -> String {
        let pattern = #"[A-Z0-9._%+\-]+@[A-Z0-9.\-]+\.[A-Z]{2,}"#
        return matches(pattern: pattern, in: text, options: [.caseInsensitive]).joined(separator: "\n")
    }

    static func countSummary(_ text: String) -> String {
        let lines = text.isEmpty ? 0 : text.components(separatedBy: "\n").count
        let words = text.split { $0.isWhitespace || $0.isNewline }.count
        let chars = text.count
        let bytes = text.utf8.count
        var keys = 0
        if let data = text.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data),
           let dict = object as? [String: Any] {
            keys = countJSONKeys(dict)
        }
        return """
        characters: \(chars)
        utf8_bytes: \(bytes)
        lines: \(lines)
        words: \(words)
        json_keys: \(keys)
        """
    }

    static func autoFormat(_ text: String) throws -> TransformResult {
        try FormatCoordinator.format(text)
    }

    // MARK: - Internals

    private static func parseJSON(_ text: String) throws -> Any {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TextTransformError.emptyInput }
        guard let data = trimmed.data(using: .utf8) else {
            throw TextTransformError.invalidJSON("Not UTF-8")
        }
        do {
            return try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw TextTransformError.invalidJSON(error.localizedDescription)
        }
    }

    private static func serializeJSON(_ object: Any, options: JSONSerialization.WritingOptions) throws -> Data {
        guard JSONSerialization.isValidJSONObject(object) || isJSONFragment(object) else {
            throw TextTransformError.invalidJSON("Unsupported JSON value")
        }
        do {
            return try JSONSerialization.data(withJSONObject: object, options: options)
        } catch {
            throw TextTransformError.invalidJSON(error.localizedDescription)
        }
    }

    private static func isJSONFragment(_ object: Any) -> Bool {
        object is NSNumber || object is NSString || object is NSNull
    }

    private static func prettyJSONData(_ data: Data) throws -> String {
        let object = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        let pretty = try serializeJSON(
            object,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes, .fragmentsAllowed]
        )
        return String(data: pretty, encoding: .utf8) ?? "{}"
    }

    private static func jwtTimestampNotes(_ payload: [String: Any]) -> [String] {
        var notes: [String] = []
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        for key in ["exp", "iat", "nbf"] {
            if let number = payload[key] as? NSNumber {
                let date = Date(timeIntervalSince1970: number.doubleValue)
                notes.append("\(key): \(formatter.string(from: date)) (\(number.intValue))")
            }
        }
        return notes
    }

    private static func expandIndent(_ text: String, from: Int, to: Int) -> String {
        guard from > 0, to > from else { return text }
        let ratio = to / from
        return text.components(separatedBy: "\n").map { line in
            var spaces = 0
            for ch in line {
                if ch == " " { spaces += 1 } else { break }
            }
            guard spaces > 0, spaces % from == 0 else { return line }
            let level = spaces / from
            let indent = String(repeating: " ", count: level * from * ratio)
            return indent + line.dropFirst(spaces)
        }.joined(separator: "\n")
    }

    private static func prettyPrintXML(_ xml: String) -> String {
        var result = ""
        var indent = 0
        let tokens = xml
            .replacingOccurrences(of: "><", with: ">\n<")
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        for token in tokens {
            let isClosing = token.hasPrefix("</")
            let isSelfClosing = token.hasSuffix("/>") || token.hasPrefix("<?") || token.hasPrefix("<!")
            if isClosing { indent = max(0, indent - 1) }
            result += String(repeating: "  ", count: indent) + token + "\n"
            if !isClosing && !isSelfClosing && token.hasPrefix("<") && !token.contains("</") {
                indent += 1
            }
        }
        return result.trimmingCharacters(in: .newlines)
    }

    private static func identifierParts(_ text: String) -> [String] {
        let replaced = text
            .replacingOccurrences(of: #"([a-z0-9])([A-Z])"#, with: "$1 $2", options: .regularExpression)
            .replacingOccurrences(of: #"[_.\-]+"#, with: " ", options: .regularExpression)
        return replaced
            .split { $0.isWhitespace || $0.isNewline }
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    private static func matches(
        pattern: String,
        in text: String,
        options: NSRegularExpression.Options = []
    ) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: range).compactMap { match in
            Range(match.range, in: text).map { String(text[$0]) }
        }
    }

    private static func countJSONKeys(_ object: [String: Any]) -> Int {
        var total = object.count
        for value in object.values {
            if let nested = value as? [String: Any] {
                total += countJSONKeys(nested)
            } else if let array = value as? [Any] {
                for item in array {
                    if let nested = item as? [String: Any] {
                        total += countJSONKeys(nested)
                    }
                }
            }
        }
        return total
    }

    private static func fuzzyScore(needle: String, haystack: String) -> Int {
        guard !needle.isEmpty else { return 0 }
        var score = 0
        var haystackIndex = haystack.startIndex
        for ch in needle {
            var found = false
            while haystackIndex < haystack.endIndex {
                let current = haystack[haystackIndex]
                haystackIndex = haystack.index(after: haystackIndex)
                if current == ch {
                    score += 1
                    found = true
                    break
                }
            }
            if !found { return 0 }
        }
        return score
    }
}
