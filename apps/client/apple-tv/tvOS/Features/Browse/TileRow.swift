import Domain
import Presentation
import SwiftUI

/// The home page's row of tiles: where whoever is watching has finished
/// anything, the tile of that, which opens its page; and where the
/// server keeps the plays of its people, the tile of their history. A
/// press opens the tile's page.
struct TileRow: View {
    @Environment(\.phrases) private var phrases
    /// The tile of what was finished; nil while nothing was.
    var watched: WatchedTile?
    var focusWatched: (WatchedTile) -> Void = { _ in }
    /// The tile of the plays' history is there.
    var hasHistory = false
    var focusHistory: () -> Void = {}
    /// The page's word on which of its cards has the focus.
    let focused: FocusState<BrowseCard?>.Binding
    @Environment(\.openRoute) private var openRoute

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 26) {
                if let watched {
                    Button { openRoute(.watched) } label: { WatchedTileCard() }
                        .buttonStyle(CardButtonStyle { focusWatched(watched) })
                        .focused(focused, equals: watched.card)
                        .accessibilityLabel(phrases.browse.watchedTile)
                        .accessibilityIdentifier("home.watched")
                }
                if hasHistory {
                    Button { openRoute(.history) } label: { HistoryTileCard() }
                        .buttonStyle(CardButtonStyle { focusHistory() })
                        .focused(focused, equals: BrowseModel.historyCard)
                        .accessibilityLabel(phrases.history.historyTile)
                        .accessibilityIdentifier("home.history")
                }
            }
            .padding(.vertical, 22)
            .padding(.horizontal, Layout.gutter)
        }
        .scrollClipDisabled()
        .focusSection()
    }
}
