import Domain
import Presentation
import SwiftUI

/// The streaming services as one row of tiles on the home page: a
/// press opens the service's own page. After them, where whoever is
/// watching has finished anything, the tile of that, which opens its
/// page; and where the server keeps the plays of its people, the tile of
/// their history. All of them fit the screen, so the row never has to be
/// moved along to see what there is.
struct ServiceRow: View {
    @Environment(\.phrases) private var phrases
    let tiles: [ServiceTile]
    var focus: (ServiceTile) -> Void = { _ in }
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
        VStack(alignment: .leading, spacing: 4) {
            Text(phrases.browse.services)
                .accessibilityIdentifier("home.services")
                .font(.system(size: 31, weight: .bold))
                .padding(.leading, Layout.gutter)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 26) {
                    let size = Layout.service(among: tiles.count + (watched == nil ? 0 : 1) + (hasHistory ? 1 : 0))
                    ForEach(tiles) { tile in
                        Button { openRoute(.service(tile.chart)) } label: { ServiceTileCard(tile: tile, size: size) }
                            .buttonStyle(CardButtonStyle { focus(tile) })
                            .focused(focused, equals: tile.card)
                            .accessibilityLabel(phrases.browse.serviceTile(tile.name))
                            .accessibilityIdentifier("home.service.\(tile.chart.rawValue)")
                    }
                    if let watched {
                        Button { openRoute(.watched) } label: { WatchedTileCard(size: size) }
                            .buttonStyle(CardButtonStyle { focusWatched(watched) })
                            .focused(focused, equals: watched.card)
                            .accessibilityLabel(phrases.browse.watchedTile)
                            .accessibilityIdentifier("home.watched")
                    }
                    if hasHistory {
                        Button { openRoute(.history) } label: { HistoryTileCard(size: size) }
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
        }
        .focusSection()
    }
}
