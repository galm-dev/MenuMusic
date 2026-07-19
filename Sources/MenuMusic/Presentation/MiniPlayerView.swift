import SwiftUI

struct MiniPlayerView: View {
    @ObservedObject var store: PlaybackStore
    @ObservedObject var presentation: MiniPlayerPresentationState
    @ObservedObject var spotifyAccount: SpotifyAccountController
    var showHistory: () -> Void = {}

    @State private var seeking = false
    @State private var draftPosition = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if presentation.isExpanded {
                expandedPlayer
            } else {
                compactPlayer
            }
        }
        .background(MenuMusicSurface())
        .overlay(alignment: .topTrailing) {
            if let feedback = store.trackActionFeedback {
                TrackActionFeedbackView(message: feedback)
                    .padding(8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: store.trackActionFeedback)
        .task { store.start() }
    }

    private var compactPlayer: some View {
        HStack(spacing: 12) {
            ArtworkView(url: store.snapshot.track?.artworkURL, size: 62)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 2) {
                    Text(store.snapshot.track?.title ?? L10n.string("Nothing playing"))
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    playerToolbar(compact: true)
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
                    .accessibilityLabel("Playback position")
                    .accessibilityValue(playbackPositionAccessibilityValue)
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
        .frame(width: 344, height: 110)
    }

    private var expandedPlayer: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                ArtworkView(url: store.snapshot.track?.artworkURL, size: 88)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 4) {
                        Text(store.snapshot.track?.title ?? L10n.string("Nothing playing"))
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        playerToolbar(compact: false)
                    }
                    Text(store.snapshot.track?.artist ?? "Spotify")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(store.snapshot.track?.album ?? L10n.string("Choose a track in Spotify"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    Button("Playback History", systemImage: "clock.arrow.circlepath", action: showHistory)
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            expandedProgress
                .padding(.top, 14)

            PlaybackControls(
                store: store,
                enabled: store.snapshot.track != nil
            )
            .padding(.vertical, 9)

            QuietDivider()

            HStack(spacing: 8) {
                Button("Open Spotify", systemImage: "arrow.up.right") { store.openSpotify() }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Space · ←/→ · H · ⌘C · E · P")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.tertiary)
                    .help("Keyboard: play/pause, previous/next, history, copy, resize, and pin")
                    .accessibilityLabel("Keyboard shortcuts: Space play or pause, arrows previous or next, H history, Command C copy, E resize, P pin")
            }
            .padding(.top, 9)
        }
        .padding(16)
        .frame(minWidth: 360, idealWidth: 380, maxWidth: .infinity)
        .frame(minHeight: 230, idealHeight: 250, maxHeight: .infinity)
    }

    private var expandedProgress: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { seeking ? draftPosition : store.snapshot.position },
                    set: { draftPosition = $0 }
                ),
                in: 0...max(store.snapshot.track?.duration ?? 1, 1),
                onEditingChanged: { editing in
                    if editing {
                        seeking = true
                        draftPosition = store.snapshot.position
                    } else {
                        let target = draftPosition
                        Task {
                            await store.seek(to: target)
                            seeking = false
                        }
                    }
                }
            )
            .controlSize(.small)
            .tint(store.phase == .playing || seeking ? MenuMusicStyle.accent : Color.secondary)
            .disabled(store.snapshot.track == nil || !store.snapshot.capabilities.canSeek)
            .accessibilityLabel("Playback position")
            .accessibilityValue(playbackPositionAccessibilityValue)

            HStack {
                Text(DurationFormatter.string(from: seeking ? draftPosition : store.snapshot.position))
                Spacer()
                Text(DurationFormatter.string(from: store.snapshot.track?.duration ?? 0))
            }
            .font(.system(size: 10).monospacedDigit())
            .foregroundStyle(.tertiary)
        }
    }

    private func playerToolbar(compact: Bool) -> some View {
        HStack(spacing: 0) {
            SpotifyLikeButton(account: spotifyAccount, track: store.snapshot.track, compact: true)
            TrackActionsMenu(store: store, compact: true)

            if compact {
                Button(action: showHistory) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 10.5, weight: .semibold))
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Playback History")
                .accessibilityLabel("Playback History")
            }

            Button {
                presentation.isPinned.toggle()
            } label: {
                Image(systemName: presentation.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 10.5, weight: .semibold))
                    .frame(width: compact ? 20 : 23, height: compact ? 20 : 23)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(presentation.isPinned ? MenuMusicStyle.accent : Color.secondary)
            .help(L10n.string(presentation.isPinned ? "Keep above other windows: On" : "Keep above other windows: Off"))
            .accessibilityLabel(L10n.string("Keep above other windows"))
            .accessibilityValue(L10n.string(presentation.isPinned ? "On" : "Off"))

            Button {
                presentation.isExpanded.toggle()
            } label: {
                Image(systemName: presentation.isExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 10.5, weight: .semibold))
                    .frame(width: compact ? 20 : 23, height: compact ? 20 : 23)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(L10n.string(presentation.isExpanded ? "Use compact player" : "Expand player"))
            .accessibilityLabel(L10n.string(presentation.isExpanded ? "Use compact player" : "Expand player"))
        }
    }

    private var playbackPositionAccessibilityValue: String {
        L10n.format(
            "%@ of %@",
            DurationFormatter.string(from: seeking ? draftPosition : store.snapshot.position),
            DurationFormatter.string(from: store.snapshot.track?.duration ?? 0)
        )
    }
}
