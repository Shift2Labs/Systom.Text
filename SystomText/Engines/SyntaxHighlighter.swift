import AppKit
import Foundation

/// Lightweight token highlighter producing `NSAttributedString` without third-party deps.
enum SyntaxHighlighter {
    static func highlight(
        _ text: String,
        kind: ContentKind,
        fontSize: CGFloat = 13
    ) -> NSAttributedString {
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        let base = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: font,
                .foregroundColor: NSColor.labelColor
            ]
        )

        switch kind {
        case .json:
            applyJSON(to: base)
        case .xml:
            applyXML(to: base)
        case .markdown:
            applyMarkdown(to: base)
        case .sql:
            applySQL(to: base)
        case .yaml:
            applyYAML(to: base)
        default:
            break
        }
        return base
    }

    // MARK: - JSON

    private static func applyJSON(to text: NSMutableAttributedString) {
        color(pattern: #""(?:\\.|[^"\\])*""#, in: text, color: .systemGreen)
        color(pattern: #":\s*(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)"#, in: text, color: .systemOrange, group: 1)
        color(pattern: #"\b(true|false|null)\b"#, in: text, color: .systemPurple)
    }

    // MARK: - XML

    private static func applyXML(to text: NSMutableAttributedString) {
        color(pattern: #"<!--[\s\S]*?-->"#, in: text, color: .secondaryLabelColor)
        color(pattern: #"</?[A-Za-z_:][\w.\-:]*"#, in: text, color: .systemBlue)
        color(pattern: #"\s([A-Za-z_:][\w.\-:]*)="#, in: text, color: .systemTeal, group: 1)
        color(pattern: #""[^"]*""#, in: text, color: .systemGreen)
    }

    // MARK: - Markdown

    private static func applyMarkdown(to text: NSMutableAttributedString) {
        color(pattern: #"^#{1,6}\s.+$"#, in: text, color: .systemBlue, options: [.anchorsMatchLines])
        color(pattern: #"`[^`]+`"#, in: text, color: .systemPink)
        color(pattern: #"\*\*[^*]+\*\*"#, in: text, color: .labelColor)
        color(pattern: #"```[\s\S]*?```"#, in: text, color: .systemGreen)
    }

    // MARK: - SQL

    private static func applySQL(to text: NSMutableAttributedString) {
        let keywords = [
            "SELECT", "FROM", "WHERE", "AND", "OR", "INSERT", "INTO", "VALUES", "UPDATE",
            "SET", "DELETE", "CREATE", "TABLE", "ALTER", "DROP", "JOIN", "LEFT", "RIGHT",
            "INNER", "OUTER", "ON", "GROUP", "BY", "ORDER", "LIMIT", "OFFSET", "AS", "WITH",
            "DISTINCT", "HAVING", "NULL", "NOT", "IN", "EXISTS", "CASE", "WHEN", "THEN", "ELSE", "END"
        ]
        let pattern = "\\b(\(keywords.joined(separator: "|")))\\b"
        color(pattern: pattern, in: text, color: .systemPurple, options: [.caseInsensitive])
        color(pattern: #"'([^']|'')*'"#, in: text, color: .systemGreen)
        color(pattern: #"--.*$"#, in: text, color: .secondaryLabelColor, options: [.anchorsMatchLines])
    }

    // MARK: - YAML

    private static func applyYAML(to text: NSMutableAttributedString) {
        color(pattern: #"^\s*[\w.-]+\s*:"#, in: text, color: .systemBlue, options: [.anchorsMatchLines])
        color(pattern: #"[#].*$"#, in: text, color: .secondaryLabelColor, options: [.anchorsMatchLines])
        color(pattern: #""[^"]*"|'[^']*'"#, in: text, color: .systemGreen)
    }

    // MARK: - Helpers

    private static func color(
        pattern: String,
        in text: NSMutableAttributedString,
        color: NSColor,
        group: Int = 0,
        options: NSRegularExpression.Options = []
    ) {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return }
        let full = NSRange(location: 0, length: text.length)
        for match in regex.matches(in: text.string, options: [], range: full) {
            let range = match.range(at: group)
            guard range.location != NSNotFound else { continue }
            text.addAttribute(.foregroundColor, value: color, range: range)
        }
    }
}
