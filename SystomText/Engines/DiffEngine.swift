import Foundation

/// One line in a unified / side-by-side diff.
struct DiffLine: Equatable, Identifiable {
    enum Kind: String, Equatable {
        case same
        case added
        case removed
    }

    let id: UUID
    let kind: Kind
    let text: String
    let leftNumber: Int?
    let rightNumber: Int?

    init(
        id: UUID = UUID(),
        kind: Kind,
        text: String,
        leftNumber: Int? = nil,
        rightNumber: Int? = nil
    ) {
        self.id = id
        self.kind = kind
        self.text = text
        self.leftNumber = leftNumber
        self.rightNumber = rightNumber
    }
}

struct DiffResult: Equatable {
    let lines: [DiffLine]
    let addedCount: Int
    let removedCount: Int

    var isIdentical: Bool { addedCount == 0 && removedCount == 0 }
}

/// Line-oriented LCS diff for scratchpad / clipboard comparisons.
enum DiffEngine {
    static func compare(left: String, right: String) -> DiffResult {
        let leftLines = splitLines(left)
        let rightLines = splitLines(right)
        let edits = lcsEdits(a: leftLines, b: rightLines)

        var lines: [DiffLine] = []
        var leftNumber = 1
        var rightNumber = 1
        var added = 0
        var removed = 0

        for edit in edits {
            switch edit {
            case .same(let text):
                lines.append(
                    DiffLine(kind: .same, text: text, leftNumber: leftNumber, rightNumber: rightNumber)
                )
                leftNumber += 1
                rightNumber += 1
            case .remove(let text):
                lines.append(DiffLine(kind: .removed, text: text, leftNumber: leftNumber, rightNumber: nil))
                leftNumber += 1
                removed += 1
            case .insert(let text):
                lines.append(DiffLine(kind: .added, text: text, leftNumber: nil, rightNumber: rightNumber))
                rightNumber += 1
                added += 1
            }
        }

        return DiffResult(lines: lines, addedCount: added, removedCount: removed)
    }

    static func unifiedString(left: String, right: String) -> String {
        let result = compare(left: left, right: right)
        return result.lines.map { line in
            switch line.kind {
            case .same: return "  \(line.text)"
            case .added: return "+ \(line.text)"
            case .removed: return "- \(line.text)"
            }
        }.joined(separator: "\n")
    }

    private enum Edit: Equatable {
        case same(String)
        case insert(String)
        case remove(String)
    }

    private static func splitLines(_ text: String) -> [String] {
        if text.isEmpty { return [] }
        var lines = text.components(separatedBy: "\n")
        if text.hasSuffix("\n"), lines.last?.isEmpty == true {
            lines.removeLast()
        }
        return lines
    }

    private static func lcsEdits(a: [String], b: [String]) -> [Edit] {
        let n = a.count
        let m = b.count
        if n == 0 { return b.map { .insert($0) } }
        if m == 0 { return a.map { .remove($0) } }

        var table = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        for i in 1...n {
            for j in 1...m {
                if a[i - 1] == b[j - 1] {
                    table[i][j] = table[i - 1][j - 1] + 1
                } else {
                    table[i][j] = max(table[i - 1][j], table[i][j - 1])
                }
            }
        }

        var edits: [Edit] = []
        var i = n
        var j = m
        while i > 0 || j > 0 {
            if i > 0, j > 0, a[i - 1] == b[j - 1] {
                edits.append(.same(a[i - 1]))
                i -= 1
                j -= 1
            } else if j > 0, i == 0 || table[i][j - 1] >= table[i - 1][j] {
                edits.append(.insert(b[j - 1]))
                j -= 1
            } else if i > 0 {
                edits.append(.remove(a[i - 1]))
                i -= 1
            }
        }
        return edits.reversed()
    }
}
