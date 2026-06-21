import AppKit
import PomodropCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = PomodoroStore()
    private lazy var settingsWindowController = SettingsWindowController(store: store)
    private lazy var islandWindowController = IslandWindowController(store: store) { [weak self] in
        self?.settingsWindowController.show()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        islandWindowController.show()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.stop()
    }
}
