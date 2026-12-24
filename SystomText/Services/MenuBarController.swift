import AppKit

/// Menu bar companion with quick clipboard actions and recent history.
@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let clipboard: ClipboardHistoryStore
    private let scratchpad: ScratchpadStore
    private let openMainWindow: () -> Void
    private let onTogglePause: () -> Void

    init(
        clipboard: ClipboardHistoryStore,
        scratchpad: ScratchpadStore,
        openMainWindow: @escaping () -> Void,
        onTogglePause: @escaping () -> Void
    ) {
        self.clipboard = clipboard
        self.scratchpad = scratchpad
        self.openMainWindow = openMainWindow
        self.onTogglePause = onTogglePause
        super.init()
    }

    func install() {
        guard statusItem == nil else {
            rebuildMenu()
            return
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(
                systemSymbolName: "curlybraces",
                accessibilityDescription: "Systom.Text"
            )
            button.image?.isTemplate = true
            button.toolTip = "Systom.Text"
        }
        statusItem = item
        rebuildMenu()
    }

    func uninstall() {
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
        statusItem = nil
    }

    func rebuildMenu() {
        guard let statusItem else { return }
        statusItem.menu = buildMenu()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()

        let title = NSMenuItem(title: "Systom.Text", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: "Open Systom.Text",
            action: #selector(handleOpen),
            keyEquivalent: "o"
        )
        openItem.target = self
        menu.addItem(openItem)
        menu.addItem(.separator())

        addAction(menu, title: "Pretty-Print Clipboard JSON & Copy", action: #selector(handlePrettyJSON))
        addAction(menu, title: "Minify Clipboard JSON & Copy", action: #selector(handleMinifyJSON))
        addAction(menu, title: "Decode Clipboard JWT & View", action: #selector(handleDecodeJWT))
        addAction(menu, title: "Stage Clipboard in New Scratch Tab", action: #selector(handleStageClipboard))
        menu.addItem(.separator())

        let recentHeader = NSMenuItem(title: "Recent Clipboard", action: nil, keyEquivalent: "")
        recentHeader.isEnabled = false
        menu.addItem(recentHeader)

        let recent = clipboard.recentEntries
        if recent.isEmpty {
            let empty = NSMenuItem(title: "No recent items", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            for (index, entry) in recent.enumerated() {
                let titleText = truncated(entry.preview, limit: 48)
                let item = NSMenuItem(
                    title: titleText,
                    action: #selector(handleCopyRecent(_:)),
                    keyEquivalent: index < 9 ? "\(index + 1)" : ""
                )
                item.target = self
                item.representedObject = entry.id.uuidString
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        let pauseTitle = clipboard.isPaused ? "Resume Clipboard History" : "Pause Clipboard History"
        addAction(menu, title: pauseTitle, action: #selector(handleTogglePause))

        menu.addItem(.separator())
        let quitItem = NSMenuItem(
            title: "Quit Systom.Text",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quitItem)
        return menu
    }

    private func addAction(_ menu: NSMenu, title: String, action: Selector) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
    }

    private func truncated(_ text: String, limit: Int) -> String {
        if text.count <= limit { return text }
        return String(text.prefix(limit)) + "…"
    }

    @objc private func handleOpen() {
        openMainWindow()
    }

    @objc private func handleTogglePause() {
        onTogglePause()
        rebuildMenu()
    }

    @objc private func handlePrettyJSON() {
        transformClipboard(.jsonPrettySorted)
    }

    @objc private func handleMinifyJSON() {
        transformClipboard(.jsonMinify)
    }

    @objc private func handleDecodeJWT() {
        do {
            let result = try TextTransformEngine.apply(.jwtDecode, to: clipboard.currentText)
            clipboard.copyToPasteboard(result.output)
            _ = scratchpad.pasteFromClipboard(result.output)
            openMainWindow()
            NotificationCenter.default.post(
                name: .systomNavigateSection,
                object: nil,
                userInfo: ["section": SidebarSection.scratchpad.rawValue]
            )
        } catch {
            NSSound.beep()
        }
        rebuildMenu()
    }

    @objc private func handleStageClipboard() {
        _ = scratchpad.pasteFromClipboard(clipboard.currentText)
        openMainWindow()
        NotificationCenter.default.post(
            name: .systomNavigateSection,
            object: nil,
            userInfo: ["section": SidebarSection.scratchpad.rawValue]
        )
        rebuildMenu()
    }

    @objc private func handleCopyRecent(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let id = UUID(uuidString: raw),
              let entry = clipboard.entries.first(where: { $0.id == id }) else { return }
        clipboard.copyToPasteboard(entry.text)
    }

    private func transformClipboard(_ id: TextTransformID) {
        do {
            let result = try TextTransformEngine.apply(id, to: clipboard.currentText)
            clipboard.copyToPasteboard(result.output)
        } catch {
            NSSound.beep()
        }
        rebuildMenu()
    }
}

extension Notification.Name {
    static let systomNavigateSection = Notification.Name("systom.text.navigateSection")
    static let systomToggleWindow = Notification.Name("systom.text.toggleWindow")
    static let systomShowPalette = Notification.Name("systom.text.showPalette")
}
