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
            let showsMiniPlayer = ProcessInfo.processInfo.arguments.contains("--ui-test-mini")
            let contentSize = showsMiniPlayer
                ? NSSize(width: 320, height: 110)
                : NSSize(width: 360, height: 500)
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: contentSize),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = showsMiniPlayer ? "MenuMusic Mini Player UI Test" : "MenuMusic UI Test"
            let rootView = showsMiniPlayer
                ? AnyView(MiniPlayerView(store: store))
                : AnyView(PlaybackPopoverView(store: store))
            let hostingController = NSHostingController(rootView: rootView)
            hostingController.sizingOptions = []
            window.contentViewController = hostingController
            window.setContentSize(contentSize)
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
