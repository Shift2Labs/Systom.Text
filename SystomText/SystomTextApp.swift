import AppKit
import SwiftUI

@main
struct SystomTextApp: App {
    @StateObject private var clipboard = ClipboardHistoryStore()
    @StateObject private var scratchpad = ScratchpadStore()
    @StateObject private var cheatsheets = CheatsheetStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(clipboard)
                .environmentObject(scratchpad)
                .environmentObject(cheatsheets)
                .onAppear {
                    clipboard.startMonitoring()
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
                .onDisappear {
                    clipboard.stopMonitoring()
                }
        }
        .defaultSize(width: 960, height: 640)
    }
}
