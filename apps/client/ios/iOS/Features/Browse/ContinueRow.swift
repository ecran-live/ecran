import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What there is to go on watching, each with how far it was watched.
struct ContinueRow: View {
    @Environment(\.phrases) private var phrases
    /// "Continue watching", or with whose it is.
    let heading: String
    let items: [ContinueItem]
    @Environment(\.startPlay) private var startPlay

    var body: some View {
        RowScroller(heading: heading) {
            // A card is its title's (the row has a title once): it stays
            // the same card when a play moves it on to the next episode.
            ForEach(items, id: \.title.id) { item in
                // A tap plays it from where it was left.
                Button { startPlay(item.intent) } label: { ContinueCard(item: item) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("continue.card")
                    .accessibilityLabel(phrases.browse.continueCard(item.title.name, item.caption))
            }
        }
    }
}

private struct ContinueCard: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    let item: ContinueItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            RemoteImage(url: item.art, symbol: "play.rectangle")
                .frame(width: layout.wide.width, height: layout.wide.height)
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
            Text(item.title.name)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
            // A new episode says which it is, where another says what is left of it.
            Text(item.isNew ? item.intent.episode?.place ?? item.caption : item.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: layout.wide.width, alignment: .leading)
        .risesUnderThePointer(by: 1.03, outlined: false)
    }
}
