import SwiftUI

struct ArtworkView: View {
    let url: URL?
    var size: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.13), Color.white.opacity(0.045)]
                            : [Color.black.opacity(0.075), Color.black.opacity(0.025)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.3, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: min(size * 0.12, MenuMusicStyle.artworkRadius), style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: min(size * 0.12, MenuMusicStyle.artworkRadius), style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.13), radius: 5, y: 2)
        .accessibilityLabel("Album artwork")
    }
}
