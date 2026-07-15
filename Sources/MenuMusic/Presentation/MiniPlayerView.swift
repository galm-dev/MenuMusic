import SwiftUI

struct MiniPlayerView: View {
    @ObservedObject var store: PlaybackStore

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: store.snapshot.track?.artworkURL, size: 64)
            VStack(alignment: .leading, spacing: 5) {
                Text(store.snapshot.track?.title ?? "Nothing playing")
                    .font(.headline).lineLimit(1)
                Text(store.snapshot.track?.artist ?? "Spotify")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                ProgressView(value: store.snapshot.position, total: max(store.snapshot.track?.duration ?? 1, 1))
                PlaybackControls(store: store, compact: true)
            }
        }
        .padding(12)
        .frame(width: 320)
        .background(.ultraThinMaterial)
        .task { store.start() }
    }
}
