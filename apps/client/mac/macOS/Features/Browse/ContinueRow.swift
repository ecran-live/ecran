import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What there is to go on watching, each with how far it was watched: a
/// click plays it from where it stopped. A right-click offers to take
/// one off the row.
struct ContinueRow: View {
    @Environment(\.phrases) private var phrases
    /// "Continue watching", or with whose it is.
    let heading: String
    let items: [ContinueItem]
    var forget: (ContinueItem) -> Void = { _ in }
    @Environment(\.startPlay) private var startPlay

    var body: some View {
        RowScroller(heading: heading) {
            // A card is its title's (the row has a title once): it stays
            // the same card when a play moves it on to the next episode.
            ForEach(items, id: \.title.id) { item in
                // A click plays it from where it was left.
                Button { startPlay(item.intent) } label: { ContinueCard(item: item) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(phrases.browse.removeFromThisRow, role: .destructive) { forget(item) }
                    }
                    .accessibilityIdentifier("continue.card")
                    .accessibilityLabel(phrases.browse.continueCard(item.title.name, item.caption))
            }
        }
    }
}

private struct ContinueCard: View {
    @Environment(\.phrases) private var phrases
    let item: ContinueItem
    @State private var hasThePointer = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            RemoteImage(url: item.art, symbol: "play.rectangle")
                .frame(width: Layout.wide.width, height: Layout.wide.height)
                .overlay(alignment: .bottom) {
                    if item.fraction > 0 {
                        GeometryReader { geometry in
                            Rectangle().fill(.white.opacity(0.25))
                                .overlay(alignment: .leading) {
                                    Rectangle().fill(Brand.accent).frame(width: geometry.size.width * min(1, item.fraction))
                                }
                        }
                        .frame(height: 4)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if item.isNew {
                        Text(phrases.browse.newEpisode)
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Brand.accent, in: Capsule())
                            .padding(6)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Layout.corner))
                .overlay {
                    RoundedRectangle(cornerRadius: Layout.corner).strokeBorder(.white.opacity(hasThePointer ? 0.9 : 0), lineWidth: 2)
                }
            Text(item.title.name)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
            // A new episode says which it is, where another says what is left of it.
            Text(item.isNew ? item.intent.episode?.place ?? item.caption : item.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: Layout.wide.width, alignment: .leading)
        .scaleEffect(hasThePointer ? 1.03 : 1)
        .animation(.easeOut(duration: 0.12), value: hasThePointer)
        .onHover { hasThePointer = $0 }
    }
}
