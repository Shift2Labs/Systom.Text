import Foundation

/// Compatibility façade over `TextTransformEngine` for JSON pretty / minify.
enum TextFormatter {
    enum Error: Swift.Error, Equatable {
        case invalidJSON
        case emptyInput
    }

    /// Pretty-print JSON with sorted keys and 2-space indentation.
    static func prettyPrintJSON(_ text: String) throws -> String {
        do {
            return try TextTransformEngine.jsonPretty(text, spaces: 2, sortedKeys: true).output
        } catch TextTransformError.emptyInput {
            throw Error.emptyInput
        } catch {
            throw Error.invalidJSON
        }
    }

    /// Collapse JSON to a single compact line (sorted keys).
    static func minifyJSON(_ text: String) throws -> String {
        do {
            return try TextTransformEngine.jsonMinify(text).output
        } catch TextTransformError.emptyInput {
            throw Error.emptyInput
        } catch {
            throw Error.invalidJSON
        }
    }
}
