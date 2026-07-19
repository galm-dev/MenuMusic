import AppKit
import Combine
import SwiftUI

@MainActor
final class SpotifyVolumeHUDController {
    private let model = SpotifyVolumeHUDModel()
    private let popover = NSPopover()
    private var dismissTask: Task<Void, Never>?
    private var dismissDeadline: TimeInterval?

    init() {
        popover.behavior = .applicationDefined
        popover.animates = false
        popover.contentSize = NSSize(width: 238, height: 64)
        popover.contentViewController = NSHostingController(
            rootView: SpotifyVolumeHUDView(model: model)
        )
    }

    func show(volume: Double, relativeTo anchor: NSView) {
        let displayedVolume = min(max(volume, 0), 1)
        if model.volume != displayedVolume {
            model.volume = displayedVolume
        }
        if !popover.isShown {
            popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        }

        dismissDeadline = ProcessInfo.processInfo.systemUptime + 1.2
        guard dismissTask == nil else { return }
        dismissTask = Task { [weak self] in
            while !Task.isCancelled, let self, let deadline = self.dismissDeadline {
                let remaining = deadline - ProcessInfo.processInfo.systemUptime
                if remaining > 0 {
                    do {
                        try await Task.sleep(for: .seconds(remaining))
                    } catch {
                        return
                    }
                    continue
                }
                self.close()
                return
            }
        }
    }

    func close() {
        dismissDeadline = nil
        dismissTask?.cancel()
        dismissTask = nil
        popover.performClose(nil)
    }
}

@MainActor
private final class SpotifyVolumeHUDModel: ObservableObject {
    @Published var volume = 0.0
}

private struct SpotifyVolumeHUDView: View {
    @ObservedObject var model: SpotifyVolumeHUDModel

    var body: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(MenuMusicStyle.accent.opacity(0.16))
                Image(systemName: "waveform")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(MenuMusicStyle.accent)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 6) {
                Text("Spotify")
                    .font(.caption.weight(.semibold))
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.secondary.opacity(0.22))
                        Capsule()
                            .fill(MenuMusicStyle.accent)
                            .frame(width: geometry.size.width * model.volume)
                    }
                }
                .frame(height: 4)
                .transaction { transaction in
                    transaction.animation = nil
                }
                .accessibilityHidden(true)
            }

            Text("\(Int((model.volume * 100).rounded()))%")
                .font(.caption.monospacedDigit().weight(.medium))
                .frame(width: 34, alignment: .trailing)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(width: 238, height: 64)
        .background(MenuMusicSurface())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Spotify volume")
        .accessibilityValue(L10n.format("%d percent", Int((model.volume * 100).rounded())))
    }
}
