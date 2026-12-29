import Domain
import Presentation
import SwiftUI

/// What whoever is watching has finished: the films in
/// one row and the series in another, the one finished last first. A
/// press opens a title's page, from where it plays again. The top of
/// the page names the one under the focus. Opened from its tile on the
/// home page; Menu goes back there.
struct WatchedPage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: WatchedModel
    /// Which poster has the focus; nil while another page has it.
    @FocusState private var focused: BrowseCard?
    @State private var named: Title?

    init(model: WatchedModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, Layout.gutter)
                .padding(.top, 60)
                .padding(.bottom, 30)
            if model.watched.isEmpty {
                if model.isSettled {
                    StatusNote(kind: .message, headline: phrases.browse.nothingFinishedYet, detail: phrases.browse.whatIsKeptAsWatched)
                        .padding(.horizontal, Layout.gutter)
                }
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 14) {
                        if !model.watched.films.isEmpty {
                            ShelfRow(heading: phrases.search.films, titles: model.watched.films, focus: { named = $0 },
                                     identifier: "watched.films", cards: (.found(.film), $focused))
                        }
                        if !model.watched.series.isEmpty {
                            ShelfRow(heading: phrases.search.series, titles: model.watched.series, focus: { named = $0 },
                                     identifier: "watched.series", cards: (.found(.series), $focused))
                        }
                    }
                    .padding(.bottom, 80)
                }
                .scrollClipDisabled()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Brand.ground.ignoresSafeArea())
        .ignoresSafeArea()
        .task { await model.refresh() }
        .onAppear { Task { await model.refresh() } }
        .toolbar(.hidden, for: .navigationBar)
    }

    /// Whose it is, how much was finished, and which title the focus is on.
    private var header: some View {
        HStack(alignment: .lastTextBaseline, spacing: 24) {
            Text(model.heading)
                .font(.system(size: 58, weight: .heavy))
                .accessibilityIdentifier("watched.heading")
            Text(model.summary)
                .font(.system(size: 27, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Spacer(minLength: 20)
            if let named, focused != nil {
                Text([named.name, named.year].compactMap { $0 }.joined(separator: "  ·  "))
                    .font(.system(size: 31, weight: .semibold))
                    .lineLimit(1)
            }
        }
    }
}
