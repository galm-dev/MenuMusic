import SwiftUI

struct MiniPlayerView: View {
    @ObservedObject var store: PlaybackStore

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: store.snapshot.track?.artworkURL, size: 62)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(store.snapshot.track?.title ?? "Nothing playing")
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    TrackActionsMenu(store: store, compact: true)
                }
                Text(store.snapshot.track?.artist ?? "Spotify")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                ProgressView(value: store.snapshot.position, total: max(store.snapshot.track?.duration ?? 1, 1))
                    .progressViewStyle(.linear)
                    .tint(store.phase == .playing ? MenuMusicStyle.accent : Color.secondary)
                    .controlSize(.mini)
                    .padding(.top, 2)
                PlaybackControls(
                    store: store,
                    compact: true,
                    enabled: store.snapshot.track != nil
                )
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
            }
        }
        .padding(12)
        .frame(width: 320)
        .background(MenuMusicSurface())
        .overlay(alignment: .topTrailing) {
            if let feedback = store.trackActionFeedback {
                TrackActionFeedbackView(message: feedback)
                    .padding(8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: store.trackActionFeedback)
        .task { store.start() }
    }
}
