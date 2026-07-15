import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    #if UI_TEST_HOST
    private var uiTestWindowController: NSWindowController?
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isUITestHost = ProcessInfo.processInfo.arguments.contains("--ui-test")
        NSApplication.shared.setActivationPolicy(isUITestHost ? .regular : .accessory)
        if isUITestHost {
            NSApplication.shared.activate(ignoringOtherApps: true)
            #if UI_TEST_HOST
            let testStore = PlaybackStore()
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 360, height: 500),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "MenuMusic UI Test"
            let hostingController = NSHostingController(rootView: PlaybackPopoverView(store: testStore))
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
    @StateObject private var store = PlaybackStore()

    var body: some Scene {
        MenuBarExtra {
            PlaybackPopoverView(store: store)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: store.phase == .playing ? "music.note" : "music.note.list")
                if !store.menuBarTitle.isEmpty {
                    Text(store.menuBarTitle).lineLimit(1)
                }
            }
            .task { store.start() }
        }
        .menuBarExtraStyle(.window)

        Window("Mini Player", id: "mini-player") {
            MiniPlayerView(store: store)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        Settings {
            SettingsView(store: store)
        }

    }
}
