import Foundation

/// Auto-detected content kinds for badges and smart transforms.
enum ContentKind: String, CaseIterable, Identifiable, Codable, Equatable {
    case json
    case xml
    case jwt
    case url
    case base64
    case yaml
    case sql
    case markdown
    case plainText

    var id: String { rawValue }

    var badgeTitle: String {
        switch self {
        case .json: return "JSON"
        case .xml: return "XML"
        case .jwt: return "JWT"
        case .url: return "URL"
        case .base64: return "Base64"
        case .yaml: return "YAML"
        case .sql: return "SQL"
        case .markdown: return "Markdown"
        case .plainText: return "Plain Text"
        }
    }
}

/// Lightweight heuristics for classifying clipboard / buffer text.
enum ContentDetector {
    static func detect(_ text: String) -> ContentKind {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .plainText }

        if looksLikeJWT(trimmed) { return .jwt }
        if looksLikeJSON(trimmed) { return .json }
        if looksLikeXML(trimmed) { return .xml }
        if looksLikeURL(trimmed) { return .url }
        if looksLikeBase64(trimmed) { return .base64 }
        if looksLikeYAML(trimmed) { return .yaml }
        if looksLikeSQL(trimmed) { return .sql }
        if looksLikeMarkdown(trimmed) { return .markdown }
        return .plainText
    }

    static func looksLikeJSON(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = trimmed.data(using: .utf8) else { return false }
        return (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) != nil
    }

    static func looksLikeXML(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("<"), trimmed.contains(">") else { return false }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("<!doctype") || lower.hasPrefix("<?xml") { return true }
        if trimmed.hasPrefix("</") { return false }
        return trimmed.range(of: #"<[A-Za-z_:][\w.\-:]*[\s>/]"#, options: .regularExpression) != nil
    }

    static func looksLikeJWT(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts.allSatisfy({ !$0.isEmpty && isBase64URLCharset(String($0)) }) else {
            return false
        }
        guard let headerData = base64URLDecode(String(parts[0])),
              let headerObject = try? JSONSerialization.jsonObject(with: headerData),
              let header = headerObject as? [String: Any] else {
            return false
        }
        return header["alg"] != nil || header["typ"] != nil
    }

    static func looksLikeURL(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains(where: { $0.isNewline }) else { return false }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else {
            return false
        }
        return ["http", "https", "ftp", "file", "ssh", "git"].contains(scheme)
    }

    static func looksLikeBase64(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 16, trimmed.count % 4 == 0 else { return false }
        guard trimmed.unicodeScalars.allSatisfy({ isBase64Scalar($0) }) else { return false }
        guard let data = Data(base64Encoded: trimmed), !data.isEmpty else { return false }
        // Prefer printable / UTF-8 payloads so random binary blobs don't win.
        if String(data: data, encoding: .utf8) != nil { return true }
        return data.count >= 8
    }

    static func looksLikeYAML(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("---") { return true }
        let lines = trimmed.split(whereSeparator: \.isNewline).prefix(12).map(String.init)
        guard lines.count >= 2 else { return false }
        let keyValue = lines.filter {
            $0.range(of: #"^\s*[\w.-]+\s*:\s+.+$"#, options: .regularExpression) != nil
        }
        return keyValue.count >= 2 && !looksLikeJSON(trimmed)
    }

    static func looksLikeSQL(_ text: String) -> Bool {
        let upper = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let prefixes = ["SELECT ", "INSERT ", "UPDATE ", "DELETE ", "CREATE ", "ALTER ", "DROP ", "WITH "]
        return prefixes.contains(where: { upper.hasPrefix($0) })
    }

    static func looksLikeMarkdown(_ text: String) -> Bool {
        let lines = text.split(whereSeparator: \.isNewline).prefix(40).map(String.init)
        for line in lines {
            if line.hasPrefix("# ") || line.hasPrefix("## ") || line.hasPrefix("```") {
                return true
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("> ") {
                return true
            }
        }
        return text.contains("](")
    }

    // MARK: - Helpers

    static func base64URLDecode(_ string: String) -> Data? {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64.append(String(repeating: "=", count: 4 - remainder))
        }
        return Data(base64Encoded: base64)
    }

    static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func isBase64URLCharset(_ string: String) -> Bool {
        string.unicodeScalars.allSatisfy { scalar in
            (scalar >= "A" && scalar <= "Z")
                || (scalar >= "a" && scalar <= "z")
                || (scalar >= "0" && scalar <= "9")
                || scalar == "-" || scalar == "_"
        }
    }

    private static func isBase64Scalar(_ scalar: UnicodeScalar) -> Bool {
        (scalar >= "A" && scalar <= "Z")
            || (scalar >= "a" && scalar <= "z")
            || (scalar >= "0" && scalar <= "9")
            || scalar == "+" || scalar == "/" || scalar == "="
    }
}
