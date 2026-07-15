import SwiftUI

struct PlaybackControls: View {
    @ObservedObject var store: PlaybackStore
    var compact = false

    var body: some View {
        HStack(spacing: compact ? 18 : 30) {
            control("backward.fill", label: "Previous track") { await store.previous() }
            control(store.phase == .playing ? "pause.fill" : "play.fill", label: store.phase == .playing ? "Pause" : "Play") {
                await store.playPause()
            }
            .font(compact ? .title3 : .title2)
            control("forward.fill", label: "Next track") { await store.next() }
        }
        .buttonStyle(.plain)
        .disabled(!store.isPlayerAvailable)
    }

    private func control(
        _ symbol: String,
        label: String,
        action: @escaping @MainActor () async -> Void
    ) -> some View {
        Button {
            Task { await action() }
        } label: {
            Image(systemName: symbol)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .help(label)
        .accessibilityLabel(label)
    }
}
