import Foundation

struct TextStats: Equatable {
    let characters: Int
    let lines: Int
    let utf8Bytes: Int
    let words: Int

    static func measure(_ text: String) -> TextStats {
        let characters = text.count
        let utf8Bytes = text.utf8.count
        let lines: Int
        if text.isEmpty {
            lines = 0
        } else {
            lines = text.components(separatedBy: "\n").count
        }
        let words = text.split { $0.isWhitespace || $0.isNewline }.count
        return TextStats(
            characters: characters,
            lines: lines,
            utf8Bytes: utf8Bytes,
            words: words
        )
    }

    var shortSummary: String {
        "\(characters) chars · \(lines) lines · \(utf8Bytes) bytes"
    }
}
