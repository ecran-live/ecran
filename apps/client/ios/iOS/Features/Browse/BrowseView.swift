import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A page to browse: a large picture of what was being watched, and
/// under it the rows to look through; on the home page, among its first
/// rows, the tile of what was finished. The whole page moves as one, and
/// is as wide as its place.
///
/// `head`: what stands over the large picture's top where the page has
/// no side bar beside it (the brand's word, who is watching, the
/// sections to choose); nothing where it has one.
struct BrowseView<Head: View>: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.scenePhase) private var phase
    @Environment(\.posterVerbs) private var verbs
    @Environment(\.openPage) private var openPage
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @State private var model: BrowseModel
    private let head: Head

    init(model: BrowseModel, @ViewBuilder head: () -> Head = { EmptyView() }) {
        _model = State(initialValue: model)
        self.head = head()
    }

    var body: some View {
        // The large picture reaches under the clock at the screen's top;
        // what is over it keeps under the clock.
        GeometryReader { screen in
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    Hero(preview: model.preview, play: { verbs.play($0) }, isListed: model.isOnMyList, toggleListed: model.toggleMyList,
                         open: { openPage(.title($0)) }, over: screen.safeAreaInsets.top)
                        .overlay(alignment: .top) {
                            head.padding(.top, screen.safeAreaInsets.top)
                        }
                    rows
                        .padding(.top, 10)
                        .padding(.bottom, 30)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(Brand.ground.ignoresSafeArea())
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
            LazyVStack(alignment: .leading, spacing: 22) {
                if !model.continuing.isEmpty {
                    ContinueRow(heading: model.continueHeading, items: model.continuing)
                }
                if let collection = model.collection { row(collection) }
                if let watched = model.watched {
                    WatchedTileCard(tile: watched) { openPage(.watched) }
                        .padding(.horizontal, layout.gutter)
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
                        .padding(.horizontal, layout.gutter)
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
