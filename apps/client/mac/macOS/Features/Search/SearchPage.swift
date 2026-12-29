import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What the search has for what is typed in the side bar's field, in
/// the library's place: names to pick (the viewer's own before anything
/// is typed, then the ones that finish what was typed), and under them
/// the series and the films that were found, or a sentence (what to do,
/// that it is searching, that nothing was found, that it did not work).
/// What is on "My List" is marked, and a right-click puts a title on it
/// or takes it off.
struct SearchPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    let model: SearchModel

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                if !model.offers.isEmpty { names }
                found
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 18)
            .padding(.bottom, 30)
        }
        .background(Brand.ground)
        .onAppear { model.refreshListed() }
        // A play may have changed what whoever watches has watched.
        .onChange(of: isUnderAPlay) { _, under in
            if !under { model.refreshListed() }
        }
    }

    /// The names to pick: a click types one whole.
    private var names: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(model.offers) { offer in
                    Button(offer.shown) { model.pick(offer.name) }
                        .accessibilityIdentifier("search.name")
                        .accessibilityLabel(offer.name)
                }
            }
            .controlSize(.small)
            .padding(.horizontal, Layout.gutter)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private var found: some View {
        switch model.state {
        case .idle, .loading:
            if model.isSearching {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(phrases.search.searching).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else {
                ProblemNote(headline: phrases.search.searchForATitle,
                            detail: model.names.isEmpty
                                ? phrases.search.typeAtLeast(SearchModel.shortestQuery)
                                : phrases.search.pickOrType(SearchModel.shortestQuery))
            }
        case .failed(let why):
            ProblemNote(headline: model.failureHeadline, detail: why, retry: model.retry)
        case .loaded(let found):
            if found.isEmpty {
                ProblemNote(headline: phrases.search.nothingFound(for: model.foundFor ?? model.query),
                            detail: phrases.search.catalogueListsByName)
            } else {
                if !found.series.isEmpty { row(phrases.search.series, found.series) }
                if !found.films.isEmpty { row(phrases.search.films, found.films) }
            }
        }
    }

    private func row(_ heading: String, _ titles: [Title]) -> some View {
        ShelfRow(heading: heading, titles: titles, isListed: model.isOnMyList, toggleListed: model.toggleMyList, marksListed: true,
                 named: true)
    }
}
