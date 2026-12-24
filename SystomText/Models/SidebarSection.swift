import Foundation

/// Primary destinations for the Systom.Text workspace.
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

    var shortcutDigit: String {
        switch self {
        case .clipboard: return "1"
        case .scratchpad: return "2"
        case .cheatsheets: return "3"
        }
    }
}
