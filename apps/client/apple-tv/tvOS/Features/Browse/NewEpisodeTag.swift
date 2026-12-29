import SwiftUI

/// In the corner of a card or a poster: its series has a new episode.
struct NewEpisodeTag: View {
    @Environment(\.phrases) private var phrases

    var body: some View {
        Text(phrases.browse.newEpisode)
            .font(.system(size: 19, weight: .bold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(Brand.accent, in: RoundedRectangle(cornerRadius: 8))
            .shadow(color: .black.opacity(0.5), radius: 6, y: 2)
            .padding(10)
    }
}
