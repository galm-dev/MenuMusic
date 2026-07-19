import AppKit
import Combine
import SwiftUI

@MainActor
final class SpotifyVolumeHUDController {
    private let model = SpotifyVolumeHUDModel()
    private let popover = NSPopover()
    private var dismissTask: Task<Void, Never>?

    init() {
        popover.behavior = .applicationDefined
        popover.animates = true
        popover.contentSize = NSSize(width: 238, height: 64)
        popover.contentViewController = NSHostingController(
            rootView: SpotifyVolumeHUDView(model: model)
        )
    }

    func show(volume: Double, relativeTo anchor: NSView) {
        model.volume = min(max(volume, 0), 1)
        if !popover.isShown {
            popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        }

        dismissTask?.cancel()
        dismissTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(1.2))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            self?.close()
        }
    }

    func close() {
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
                ProgressView(value: model.volume)
                    .progressViewStyle(.linear)
                    .tint(MenuMusicStyle.accent)
                    .controlSize(.mini)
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
        .accessibilityValue("\(Int((model.volume * 100).rounded())) percent")
    }
}
