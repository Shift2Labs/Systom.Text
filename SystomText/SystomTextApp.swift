import AppKit
import SwiftUI

@main
struct SystomTextApp: App {
    @StateObject private var settings: SettingsStore
    @StateObject private var clipboard: ClipboardHistoryStore
    @StateObject private var scratchpad: ScratchpadStore
    @StateObject private var cheatsheets: CheatsheetStore
    @StateObject private var formatters: FormatterStore

    @State private var menuBar: MenuBarController?
    @State private var hotkeyManager = GlobalHotkeyManager()

    init() {
        let settingsStore = SettingsStore()
        _settings = StateObject(wrappedValue: settingsStore)
        _clipboard = StateObject(wrappedValue: ClipboardHistoryStore(settings: settingsStore))
        _scratchpad = StateObject(wrappedValue: ScratchpadStore())
        _cheatsheets = StateObject(
            wrappedValue: CheatsheetStore(folderURL: settingsStore.cheatsheetsFolderURL)
        )
        _formatters = StateObject(wrappedValue: FormatterStore())
    }

    var body: some Scene {
        WindowGroup("Systom.Text") {
            ContentView()
                .environmentObject(settings)
                .environmentObject(clipboard)
                .environmentObject(scratchpad)
                .environmentObject(cheatsheets)
                .environmentObject(formatters)
                .onAppear {
                    bootstrapChrome()
                }
                .onChange(of: settings.showMenuBarExtra) { _, show in
                    if show {
                        installMenuBar()
                    } else {
                        menuBar?.uninstall()
                        menuBar = nil
                    }
                }
                .onChange(of: settings.hotkeyEnabled) { _, _ in
                    refreshHotkey()
                }
                .onChange(of: settings.hotkeyKeyCode) { _, _ in
                    refreshHotkey()
                }
                .onChange(of: settings.hotkeyModifiers) { _, _ in
                    refreshHotkey()
                }
                .onReceive(NotificationCenter.default.publisher(for: .systomToggleWindow)) { _ in
                    toggleMainWindow()
                }
        }
        .defaultSize(width: 1040, height: 680)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Navigate") {
                Button("Clipboard") {
                    NotificationCenter.default.post(
                        name: .systomNavigateSection,
                        object: nil,
                        userInfo: ["section": SidebarSection.clipboard.rawValue]
                    )
                }
                .keyboardShortcut("1", modifiers: [.command])
                Button("Scratchpad") {
                    NotificationCenter.default.post(
                        name: .systomNavigateSection,
                        object: nil,
                        userInfo: ["section": SidebarSection.scratchpad.rawValue]
                    )
                }
                .keyboardShortcut("2", modifiers: [.command])
                Button("Cheatsheets") {
                    NotificationCenter.default.post(
                        name: .systomNavigateSection,
                        object: nil,
                        userInfo: ["section": SidebarSection.cheatsheets.rawValue]
                    )
                }
                .keyboardShortcut("3", modifiers: [.command])
                Divider()
                Button("Command Palette") {
                    NotificationCenter.default.post(name: .systomShowPalette, object: nil)
                }
                .keyboardShortcut("k", modifiers: [.command])
            }
            CommandMenu("Clipboard") {
                Button(clipboard.isPaused ? "Resume History" : "Pause History") {
                    clipboard.togglePaused()
                    menuBar?.rebuildMenu()
                }
                Button("Pretty-Print Clipboard JSON") {
                    if let result = try? TextTransformEngine.apply(.jsonPrettySorted, to: clipboard.currentText) {
                        clipboard.replaceCurrentText(result.output)
                    }
                }
            }
        }

        Settings {
            SettingsView()
                .environmentObject(settings)
                .environmentObject(clipboard)
                .environmentObject(cheatsheets)
                .environmentObject(formatters)
        }
    }

    private func bootstrapChrome() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if settings.showMenuBarExtra {
            installMenuBar()
        }
        refreshHotkey()
        if settings.launchAtLogin {
            _ = LaunchAtLoginHelper.setEnabled(true)
        }
    }

    private func installMenuBar() {
        guard menuBar == nil else {
            menuBar?.rebuildMenu()
            return
        }
        let controller = MenuBarController(
            clipboard: clipboard,
            scratchpad: scratchpad,
            openMainWindow: {
                bringMainWindowForward()
            },
            onTogglePause: {
                clipboard.togglePaused()
            }
        )
        controller.install()
        menuBar = controller
    }

    private func refreshHotkey() {
        hotkeyManager.onHotkey = {
            NotificationCenter.default.post(name: .systomToggleWindow, object: nil)
        }
        hotkeyManager.update(
            enabled: settings.hotkeyEnabled,
            keyCode: settings.hotkeyKeyCode,
            modifiers: settings.hotkeyModifiers
        )
    }

    private func toggleMainWindow() {
        if NSApp.isActive, NSApp.windows.contains(where: { $0.isKeyWindow && $0.isVisible }) {
            NSApp.hide(nil)
        } else {
            bringMainWindowForward()
        }
    }

    private func bringMainWindowForward() {
        NSApp.setActivationPolicy(.regular)
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.canBecomeKey }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            for window in NSApp.windows {
                window.makeKeyAndOrderFront(nil)
            }
        }
    }
}
