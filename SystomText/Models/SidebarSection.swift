import Foundation

/// Primary sidebar destinations for the v0.1 two-pane shell.
enum SidebarSection: String, CaseIterable, Identifiable, Hashable {
    case clipboard
    case scratchpad
    case cheatsheets

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clipboard: return "Clipboard"
        case .scratchpad: return "Scratchpad"
        case .cheatsheets: return "Cheatsheets"
        }
    }

    var systemImage: String {
        switch self {
        case .clipboard: return "doc.on.clipboard"
        case .scratchpad: return "note.text"
        case .cheatsheets: return "book"
        }
    }
}
