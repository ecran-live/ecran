import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What the search has for what is typed: names to pick (the viewer's
/// own before anything is typed, then the ones that finish what was
/// typed), and under them the series and the films that were found, or
/// a sentence (what to do, that it is searching, that nothing was
/// found, that it did not work). What is on "My List" is marked, and a
/// hold on a poster puts a title on it or takes it off.
///
/// Where it is typed is not this page's: the field of the search's own
/// tab where the library is narrow, the side bar's where it is wide.
struct SearchPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    let model: SearchModel

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                if !model.offers.isEmpty { names }
                found
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14)
            .padding(.bottom, 30)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Brand.ground.ignoresSafeArea())
        .onAppear { model.refreshListed() }
        // A play may have changed what whoever watches has watched.
        .onChange(of: isUnderAPlay) { _, under in
            if !under { model.refreshListed() }
        }
    }

    /// The names to pick: a tap types one whole.
    private var names: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 7) {
                ForEach(model.offers) { offer in
                    Button { model.pick(offer.name) } label: {
                        Text(offer.shown)
                            .font(.footnote.weight(.medium))
                            .lineLimit(1)
                            .padding(.horizontal, 13)
                            .frame(height: 32)
                            .overlay { Capsule().strokeBorder(.white.opacity(0.3)) }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("search.name")
                    .accessibilityLabel(offer.name)
                }
            }
            .padding(.horizontal, layout.gutter)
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
                    .padding(.horizontal, layout.gutter)
            }
        case .failed(let why):
            ProblemNote(headline: model.failureHeadline, detail: why, retry: model.retry)
                .padding(.horizontal, layout.gutter)
        case .loaded(let found):
            if found.isEmpty {
                ProblemNote(headline: phrases.search.nothingFound(for: model.foundFor ?? model.query),
                            detail: phrases.search.catalogueListsByName)
                    .padding(.horizontal, layout.gutter)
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
