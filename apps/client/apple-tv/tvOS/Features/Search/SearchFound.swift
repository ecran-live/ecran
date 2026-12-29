import Domain
import Presentation
import SwiftUI

/// What the search has to show for what is typed, under either
/// keyboard: the rows of series and films, or a sentence (what to do,
/// that it is searching, that nothing was found, that it did not work).
struct SearchFound: View {
    @Environment(\.phrases) private var phrases
    let model: SearchModel
    /// The page's word on which poster has the focus.
    let focused: FocusState<BrowseCard?>.Binding

    var body: some View {
        switch model.state {
        case .idle, .loading:
            if model.isSearching {
                StatusNote(kind: .waiting, headline: phrases.search.searching)
            } else {
                StatusNote(kind: .message, headline: phrases.search.searchForATitle,
                           detail: model.names.isEmpty
                               ? phrases.search.typeAtLeast(SearchModel.shortestQuery)
                               : phrases.search.pickOrType(SearchModel.shortestQuery))
            }
        case .failed(let why):
            StatusNote(kind: .message, headline: model.failureHeadline, detail: why, retry: model.retry)
        case .loaded(let found):
            if found.isEmpty {
                StatusNote(kind: .message, headline: phrases.search.nothingFound(for: model.foundFor ?? model.query),
                           detail: phrases.search.catalogueListsByName)
            } else {
                if !found.series.isEmpty { row(phrases.search.series, found.series, .series) }
                if !found.films.isEmpty { row(phrases.search.films, found.films, .film) }
            }
        }
    }

    private func row(_ heading: String, _ titles: [Title], _ kind: Title.Kind) -> some View {
        ShelfRow(heading: heading, titles: titles, isListed: model.isOnMyList, toggleListed: model.toggleMyList, marksListed: true,
                 cards: (.found(kind), focused))
            .padding(.horizontal, -Layout.gutter)
    }
}
