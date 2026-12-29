import Domain
import Presentation
import SwiftUI

/// What there is to go on watching: one press plays it from where it
/// stopped. Holding the button offers its page, and taking it off the row.
/// A new episode of a series somebody follows comes first, and says so.
struct ContinueRow: View {
    @Environment(\.phrases) private var phrases
    /// "Continue watching", or with whose it is.
    let heading: String
    /// Whose it is, where the Apple TV has more than one profile: their
    /// picture goes before the heading.
    var viewer: Profile?
    let items: [ContinueItem]
    var focus: (ContinueItem) -> Void = { _ in }
    var forget: (ContinueItem) -> Void = { _ in }
    /// The page's word on which of its cards has the focus.
    let focused: FocusState<BrowseCard?>.Binding
    @Environment(\.openRoute) private var openRoute

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 16) {
                if let viewer {
                    ProfilePicture(name: viewer.name, colour: viewer.colour, picture: viewer.picture, size: 46)
                        .accessibilityIdentifier("home.continue.picture")
                        .accessibilityLabel(phrases.browse.picture(of: viewer.name))
                }
                Text(heading)
                    .accessibilityIdentifier("home.continue")
                    .font(.system(size: 31, weight: .bold))
            }
            .padding(.leading, Layout.gutter)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 26) {
                    // A card is its title's (the row has a title once): it
                    // stays the same card, and keeps the focus, when a play
                    // moves it on to the next episode.
                    ForEach(items, id: \.title.id) { item in
                        Button { openRoute(.play(item.intent)) } label: { ContinueCard(item: item) }
                            .buttonStyle(CardButtonStyle { focus(item) })
                            .focused(focused, equals: BrowseCard(row: .continuing, titleID: item.title.id))
                            .contextMenu {
                                Button(phrases.browse.goToItsPage) { openRoute(.title(item.title)) }
                                Button(phrases.browse.removeFromThisRow, role: .destructive) { forget(item) }
                            }
                            .accessibilityLabel(phrases.browse.continueCard(item.title.name, item.caption))
                    }
                }
                .padding(.vertical, 22)
                .padding(.horizontal, Layout.gutter)
            }
            .scrollClipDisabled()
        }
        .focusSection()
    }
}

private struct ContinueCard: View {
    let item: ContinueItem

    var body: some View {
        RemoteImage(url: item.art, symbol: "play.rectangle")
            .frame(width: Layout.wide.width, height: Layout.wide.height)
            .overlay(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.title.name)
                        .font(.system(size: 25, weight: .bold))
                        .lineLimit(1)
                    // A new episode says so in the card's corner: under its name, where it is.
                    Text(item.isNew ? item.intent.episode?.place ?? item.caption : item.caption)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                    if item.fraction > 0 { ProgressLine(fraction: item.fraction) }
                }
                .padding(.horizontal, 18)
                .padding(.top, 50)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .top, endPoint: .bottom)
                }
            }
            .overlay(alignment: .topLeading) {
                if item.isNew { NewEpisodeTag() }
            }
    }
}
