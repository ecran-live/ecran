import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What whoever is watching has finished: the films in one row and the
/// series in another, the one finished last first. A click opens a
/// title's page, from where it plays again. Opened from its tile on
/// the home page.
struct WatchedPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @State private var model: WatchedModel

    init(model: WatchedModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 14) {
                header
                    .padding(.horizontal, Layout.gutter)
                if model.watched.isEmpty {
                    if model.isSettled {
                        ProblemNote(headline: phrases.browse.nothingFinishedYet, detail: phrases.browse.whatIsKeptAsWatched)
                    }
                } else {
                    if !model.watched.films.isEmpty {
                        ShelfRow(heading: phrases.search.films, titles: model.watched.films, named: true)
                    }
                    if !model.watched.series.isEmpty {
                        ShelfRow(heading: phrases.search.series, titles: model.watched.series, named: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 18)
            .padding(.bottom, 30)
        }
        .background(Brand.ground)
        .navigationTitle(model.heading)
        .navigationBarBackButtonHidden(isUnderAPlay)
        // When the page appears and at every return to it: a play begun
        // from a title's page may have finished something.
        .task { await model.refresh() }
        .onChange(of: isUnderAPlay) { _, under in
            if !under { Task { await model.refresh() } }
        }
    }

    /// Whose it is, and how much was finished.
    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(model.heading)
                .font(.title.weight(.bold))
                .accessibilityIdentifier("watched.heading")
            Text(model.summary)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}
