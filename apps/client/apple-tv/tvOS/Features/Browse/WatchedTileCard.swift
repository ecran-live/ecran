import SwiftUI

/// The tile of what whoever is watching has finished, after the
/// streaming services': a tick and its name on a dark
/// ground, so that it is told from the services' light tiles at a
/// glance.
struct WatchedTileCard: View {
    @Environment(\.phrases) private var phrases
    var size = Layout.service

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: size.height * 0.3, weight: .semibold))
                .foregroundStyle(Brand.accent)
            Text(phrases.browse.watchedTitles)
                .font(.system(size: 26, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 12)
        }
        .frame(width: size.width, height: size.height)
        .background(Color(white: 0.17))
    }
}
