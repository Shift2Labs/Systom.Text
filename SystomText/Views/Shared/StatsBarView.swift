import SwiftUI

struct StatsBarView: View {
    let stats: TextStats
    var timestamp: Date?
    var sourceAppName: String?
    var kind: ContentKind?

    var body: some View {
        HStack(spacing: 12) {
            if let kind {
                Text(kind.badgeTitle)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Brand.emerald.opacity(0.18))
                    .foregroundStyle(Brand.emerald)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            Text("\(stats.characters) chars")
            Text("\(stats.lines) lines")
            Text("\(stats.utf8Bytes) bytes")
            if let timestamp {
                Text(timestamp, style: .time)
            }
            if let sourceAppName, !sourceAppName.isEmpty {
                Text(sourceAppName)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}
