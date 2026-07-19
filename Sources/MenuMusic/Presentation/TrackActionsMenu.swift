import SwiftUI

struct TrackActionsMenu: View {
    @ObservedObject var store: PlaybackStore
    var track: Track?
    var compact = false

    init(store: PlaybackStore, track: Track? = nil, compact: Bool = false) {
        self.store = store
        self.track = track
        self.compact = compact
    }

    var body: some View {
        Menu {
            Button("Open Track in Spotify", systemImage: "arrow.up.right.square") {
                if let targetTrack { store.openTrack(targetTrack) }
            }
            .disabled(targetTrack?.preferredSpotifyURL == nil)

            Divider()

            ForEach(TrackCopyField.allCases) { field in
                Button(field.label, systemImage: field == .link ? "link" : "doc.on.doc") {
                    if let targetTrack { store.copyTrack(targetTrack, field: field) }
                }
                .disabled(copyValue(for: field) == nil)
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: compact ? 11 : 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: compact ? 22 : 26, height: compact ? 22 : 26)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(targetTrack == nil)
        .help("Track actions")
        .accessibilityLabel("Track actions")
    }

    private func copyValue(for field: TrackCopyField) -> String? {
        targetTrack.flatMap(field.value)
    }

    private var targetTrack: Track? { track ?? store.snapshot.track }
}

struct TrackActionFeedbackView: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 10)
            .frame(height: 27)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.16), radius: 8, y: 3)
            .accessibilityAddTraits(.isStaticText)
    }
}
