import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What whoever is watching has finished: the films in one row and the
/// series in another, the one finished last first. A tap opens a
/// title's page, from where it plays again. Opened from its tile on
/// the home page, with the way back at its top.
struct WatchedPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @State private var model: WatchedModel

    init(model: WatchedModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                header
                    .padding(.horizontal, layout.gutter)
                if model.watched.isEmpty {
                    if model.isSettled {
                        ProblemNote(headline: phrases.browse.nothingFinishedYet, detail: phrases.browse.whatIsKeptAsWatched)
                            .padding(.horizontal, layout.gutter)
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
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        .background(Brand.ground.ignoresSafeArea())
        // The heading is on the page, large: the bar has the way back alone.
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Brand.ground, for: .navigationBar)
        .toolbar(.visible, for: .navigationBar)
        // When the page appears and at every return to it: a play begun
        // from a title's page may have finished something.
        .task { await model.refresh() }
        .onChange(of: isUnderAPlay) { _, under in
            if !under { Task { await model.refresh() } }
        }
    }

    /// Whose it is, and how much was finished.
    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(model.heading)
                .font(.largeTitle.weight(.bold))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("watched.heading")
            Text(model.summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("watched.summary")
        }
    }
}
