import Foundation

/// Structural Markdown pieces used by the cheatsheet rendered view.
enum MarkdownBlock: Equatable, Identifiable {
    case heading(id: String, level: Int, text: String)
    case paragraph(id: String, text: String)
    case listItem(id: String, text: String)
    case code(id: String, language: String?, code: String)

    var id: String {
        switch self {
        case .heading(let id, _, _): return id
        case .paragraph(let id, _): return id
        case .listItem(let id, _): return id
        case .code(let id, _, _): return id
        }
    }
}

enum MarkdownSnippetParser {
    /// Parse a practical subset: headings, paragraphs, lists, fenced code blocks.
    static func parse(_ markdown: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        let lines = markdown.components(separatedBy: "\n")
        var index = 0
        var paragraphBuffer: [String] = []
        var sequence = 0

        func nextID(_ prefix: String) -> String {
            sequence += 1
            return "\(prefix)-\(sequence)"
        }

        func flushParagraph() {
            let text = paragraphBuffer.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                blocks.append(.paragraph(id: nextID("p"), text: text))
            }
            paragraphBuffer.removeAll(keepingCapacity: true)
        }

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                flushParagraph()
                let language = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                index += 1
                var codeLines: [String] = []
                while index < lines.count {
                    let codeLine = lines[index]
                    if codeLine.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                        index += 1
                        break
                    }
                    codeLines.append(codeLine)
                    index += 1
                }
                blocks.append(
                    .code(
                        id: nextID("code"),
                        language: language.isEmpty ? nil : language,
                        code: codeLines.joined(separator: "\n")
                    )
                )
                continue
            }

            if let heading = parseHeading(trimmed, id: nextID("h")) {
                flushParagraph()
                blocks.append(heading)
                index += 1
                continue
            }

            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                flushParagraph()
                let item = String(trimmed.dropFirst(2))
                blocks.append(.listItem(id: nextID("li"), text: item))
                index += 1
                continue
            }

            if trimmed.isEmpty {
                flushParagraph()
                index += 1
                continue
            }

            paragraphBuffer.append(trimmed)
            index += 1
        }

        flushParagraph()
        return blocks
    }

    /// Convenience: every fenced code block body, in document order.
    static func codeSnippets(in markdown: String) -> [String] {
        parse(markdown).compactMap { block in
            if case .code(_, _, let code) = block { return code }
            return nil
        }
    }

    private static func parseHeading(_ line: String, id: String) -> MarkdownBlock? {
        guard line.hasPrefix("#") else { return nil }
        var level = 0
        for ch in line {
            if ch == "#" { level += 1 } else { break }
        }
        guard level >= 1, level <= 6 else { return nil }
        let textStart = line.index(line.startIndex, offsetBy: level)
        let text = line[textStart...].trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return .heading(id: id, level: level, text: String(text))
    }
}
