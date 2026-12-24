import Foundation

/// Structured text transforms used by the editor toolbar (JSON pretty / minify for v0.1).
enum TextFormatter {
    enum Error: Swift.Error, Equatable {
        case invalidJSON
        case emptyInput
    }

    /// Pretty-print JSON with sorted keys and 2-space indentation.
    static func prettyPrintJSON(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw Error.emptyInput }
        let object = try jsonObject(from: trimmed)
        let data = try JSONSerialization.data(
            withJSONObject: object,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
        guard var result = String(data: data, encoding: .utf8) else {
            throw Error.invalidJSON
        }
        if !result.hasSuffix("\n") {
            result += "\n"
        }
        return result
    }

    /// Collapse JSON to a single compact line (sorted keys).
    static func minifyJSON(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw Error.emptyInput }
        let object = try jsonObject(from: trimmed)
        let data = try JSONSerialization.data(
            withJSONObject: object,
            options: [.sortedKeys, .withoutEscapingSlashes]
        )
        guard let result = String(data: data, encoding: .utf8) else {
            throw Error.invalidJSON
        }
        return result
    }

    private static func jsonObject(from text: String) throws -> Any {
        guard let data = text.data(using: .utf8) else {
            throw Error.invalidJSON
        }
        do {
            return try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw Error.invalidJSON
        }
    }
}
