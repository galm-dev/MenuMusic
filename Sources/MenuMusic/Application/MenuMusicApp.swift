import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store: PlaybackStore
    private var statusBarCoordinator: StatusBarCoordinator?

    #if UI_TEST_HOST
    private var uiTestWindowController: NSWindowController?
    #endif

    override init() {
        #if UI_TEST_HOST
        if let historyPath = ProcessInfo.processInfo.environment["MENUMUSIC_UI_TEST_HISTORY_FILE"] {
            store = PlaybackStore(
                history: PlaybackHistoryStore(fileURL: URL(fileURLWithPath: historyPath))
            )
        } else {
            store = PlaybackStore()
        }
        #else
        store = PlaybackStore()
        #endif
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isUITestHost = ProcessInfo.processInfo.arguments.contains("--ui-test")
        NSApplication.shared.setActivationPolicy(isUITestHost ? .regular : .accessory)
        statusBarCoordinator = StatusBarCoordinator(store: store)
        store.start()
        if isUITestHost {
            NSApplication.shared.activate(ignoringOtherApps: true)
            #if UI_TEST_HOST
            let showsMiniPlayer = ProcessInfo.processInfo.arguments.contains("--ui-test-mini")
            let showsHistory = ProcessInfo.processInfo.arguments.contains("--ui-test-history")
            let contentSize = if showsMiniPlayer {
                NSSize(width: 320, height: 110)
            } else if showsHistory {
                NSSize(width: 560, height: 560)
            } else {
                NSSize(width: 360, height: 500)
            }
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: contentSize),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            let windowTitle = if showsMiniPlayer {
                "MenuMusic Mini Player UI Test"
            } else if showsHistory {
                "MenuMusic History UI Test"
            } else {
                "MenuMusic UI Test"
            }
            window.title = windowTitle
            let rootView = if showsMiniPlayer {
                AnyView(MiniPlayerView(store: store))
            } else if showsHistory {
                AnyView(PlaybackHistoryView(store: store))
            } else {
                AnyView(PlaybackPopoverView(store: store))
            }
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
