import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    init(
        store: PlaybackStore,
        diagnostics: AppDiagnosticsController,
        localAutomation: LocalAutomationController,
        spotifyAccount: SpotifyAccountController
    ) {
        let hostingController = NSHostingController(
            rootView: SettingsView(
                store: store,
                diagnostics: diagnostics,
                localAutomation: localAutomation,
                spotifyAccount: spotifyAccount
            )
        )
        hostingController.sizingOptions = []

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 620),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.string("MenuMusic Settings")
        window.isReleasedWhenClosed = false
        window.contentViewController = hostingController
        window.setContentSize(NSSize(width: 560, height: 620))

        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show() {
        showWindow(nil)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
