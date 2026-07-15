import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = PlaybackStore()
    private var statusBarCoordinator: StatusBarCoordinator?

    #if UI_TEST_HOST
    private var uiTestWindowController: NSWindowController?
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isUITestHost = ProcessInfo.processInfo.arguments.contains("--ui-test")
        NSApplication.shared.setActivationPolicy(isUITestHost ? .regular : .accessory)
        statusBarCoordinator = StatusBarCoordinator(store: store)
        store.start()
        if isUITestHost {
            NSApplication.shared.activate(ignoringOtherApps: true)
            #if UI_TEST_HOST
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 360, height: 500),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "MenuMusic UI Test"
            let hostingController = NSHostingController(rootView: PlaybackPopoverView(store: store))
            hostingController.sizingOptions = []
            window.contentViewController = hostingController
            window.setContentSize(NSSize(width: 360, height: 500))
            window.center()
            let controller = NSWindowController(window: window)
            uiTestWindowController = controller
            controller.showWindow(nil)
            #endif
        }
    }
}

@main
struct MenuMusicApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView(store: appDelegate.store)
        }
    }
}
