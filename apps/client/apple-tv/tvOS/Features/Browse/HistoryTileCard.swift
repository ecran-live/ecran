import SwiftUI

/// The tile of the plays of whoever is watching, after the one of what
/// was finished: a clock that runs back and its name on the same dark
/// ground, so that the two are told from the services' light tiles at a
/// glance.
struct HistoryTileCard: View {
    @Environment(\.phrases) private var phrases
    var size = Layout.service

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: size.height * 0.3, weight: .semibold))
                .foregroundStyle(Brand.accent)
            Text(phrases.history.history)
                .font(.system(size: 26, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 12)
        }
        .frame(width: size.width, height: size.height)
        .background(Color(white: 0.17))
    }
}
