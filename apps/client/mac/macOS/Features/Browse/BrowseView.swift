import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A page to browse: a large picture of what was being watched, and
/// under it the rows to look through; on the home page, among its first
/// rows, the tile of what was finished. The whole page moves as one, and is as
/// wide as the window makes it.
///
/// The large picture stays what the page opened on: it does not follow
/// the pointer about.
struct BrowseView: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.openPage) private var openPage
    @Environment(\.posterVerbs) private var verbs
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @Environment(\.scenePhase) private var phase
    @State private var model: BrowseModel

    init(model: BrowseModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) {
                Hero(preview: model.preview, play: { verbs.play($0) }, isListed: model.isOnMyList, toggleListed: model.toggleMyList,
                     open: { openPage(.title($0)) })
                rows
                    .padding(.top, 6)
                    .padding(.bottom, 30)
            }
        }
        .background(Brand.ground)
        .task { await model.refreshContinuing() }
        // Which rows the catalogue has for this page is the catalogue's
        // to say, where the server keeps one: asked once.
        .task { await model.lookForShelves() }
        .onAppear(perform: lookAgain)
        // The page stays as it was under a play, and no part of it
        // appears anew when the play is over: what there is to go on
        // watching has changed all the same, and is read again.
        .onChange(of: isUnderAPlay) { _, under in
            if !under {
                lookAgain()
                Task { await model.refreshContinuing() }
            }
        }
        // The app is in front again: what was left on another device
        // meanwhile is asked for at once.
        .onChange(of: phase) { before, now in
            if now == .active, before != .active, !isUnderAPlay { lookWhereFilmsStand(anyway: true) }
        }
        // And now and again while the library shows: the server is asked
        // what changed, and no connection to it is held open.
        .task(id: isUnderAPlay) {
            guard !isUnderAPlay else { return }
            while (try? await Task.sleep(for: .seconds(60))) != nil {
                lookWhereFilmsStand(anyway: false)
            }
        }
    }

    /// Where the films of whoever is watching stand on their other
    /// devices, where the server keeps it: the rows that show it are
    /// read again once it is in.
    private func lookWhereFilmsStand(anyway: Bool) {
        Task {
            guard await dependencies.lookAtWhereFilmsStand(anyway: anyway) else { return }
            await model.refreshContinuing()
            await model.refreshWatched(lastFocusOn: nil)
        }
        // And what they put on their list or chose there: the row of the
        // list, and the mark on a poster, are read again once it is in.
        Task {
            guard await dependencies.lookAtTheListAndTheChoices(anyway: anyway) else { return }
            model.refreshListed()
        }
    }

    /// What may have changed while the page was not looked at.
    private func lookAgain() {
        model.refreshListed()
        Task { await model.refreshRows(lastFocusOn: nil) }
        Task { await model.refreshCharts(lastFocusOn: nil) }
        Task { await model.refreshWatched(lastFocusOn: nil) }
        Task { await dependencies.lookAtWhoWatches() }
        // What whoever is watching played on other devices, where their
        // profile shares its history: the rows that show it are read
        // again once it is in.
        Task {
            guard await dependencies.bringFromElsewhere() else { return }
            await model.refreshContinuing()
            await model.refreshWatched(lastFocusOn: nil)
        }
        lookWhereFilmsStand(anyway: true)
    }

    @ViewBuilder
    private var rows: some View {
        if let problem = model.problem {
            ProblemNote(headline: model.problemHeadline, detail: problem,
                        retry: { Task { await model.retry() } })
        } else {
            LazyVStack(alignment: .leading, spacing: 20) {
                if !model.continuing.isEmpty {
                    ContinueRow(heading: model.continueHeading, items: model.continuing) { item in
                        Task { await model.forget(item) }
                    }
                }
                if let collection = model.collection { row(collection) }
                // Where the Apple TV has its row of tiles: over the
                // list and the catalogue's rows, in the page's first
                // screenful.
                if let watched = model.watched {
                    WatchedTileCard(tile: watched) { openPage(.watched) }
                        .padding(.leading, Layout.gutter)
                }
                if !model.listed.isEmpty {
                    ShelfRow(heading: model.listHeading, titles: model.listed, isListed: model.isOnMyList,
                             toggleListed: model.toggleMyList, hasNewEpisode: model.hasNewEpisode)
                }
                ForEach(model.visibleShelves) { shelf in
                    row(shelf).task { await model.load(shelf) }
                }
                // Why the page has none of the catalogue's rows, under
                // what it has: a server with no catalogue says so here.
                if let notice = model.notice {
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, Layout.gutter)
                        .accessibilityIdentifier("browse.notice")
                }
            }
        }
    }

    private func row(_ shelf: Shelf) -> ShelfRow {
        ShelfRow(heading: shelf.name, titles: model.titles(on: shelf),
                 isNotHere: { model.isNotHere($0, on: shelf) },
                 isListed: model.isOnMyList, toggleListed: model.toggleMyList, marksListed: true,
                 hasNewEpisode: model.hasNewEpisode,
                 describe: shelf.query.isTheServers ? { await model.describe($0, on: shelf) } : nil)
    }
}
