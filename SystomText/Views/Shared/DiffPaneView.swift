import SwiftUI

struct DiffPaneView: View {
    let result: DiffResult

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Diff")
                    .font(.headline)
                Spacer()
                Text("+\(result.addedCount)  −\(result.removedCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(result.lines) { line in
                        HStack(alignment: .top, spacing: 8) {
                            Text(linePrefix(line))
                                .frame(width: 56, alignment: .trailing)
                                .foregroundStyle(.tertiary)
                            Text(line.text.isEmpty ? " " : line.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .font(.system(.caption, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 2)
                        .background(background(for: line.kind))
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func linePrefix(_ line: DiffLine) -> String {
        let left = line.leftNumber.map(String.init) ?? " "
        let right = line.rightNumber.map(String.init) ?? " "
        let mark: String
        switch line.kind {
        case .same: mark = " "
        case .added: mark = "+"
        case .removed: mark = "-"
        }
        return "\(left) \(right) \(mark)"
    }

    private func background(for kind: DiffLine.Kind) -> Color {
        switch kind {
        case .same: return .clear
        case .added: return Color.green.opacity(0.12)
        case .removed: return Color.red.opacity(0.12)
        }
    }
}
