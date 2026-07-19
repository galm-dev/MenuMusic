import AppKit
import SwiftUI

@MainActor
final class PlaybackHistoryWindowController: NSWindowController {
    init(store: PlaybackStore) {
        let hostingController = NSHostingController(rootView: PlaybackHistoryView(store: store))
        hostingController.sizingOptions = []

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.string("Playback History")
        window.isReleasedWhenClosed = false
        window.contentViewController = hostingController
        window.setContentSize(NSSize(width: 560, height: 560))
        window.minSize = NSSize(width: 520, height: 500)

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
