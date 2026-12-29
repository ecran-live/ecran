import Domain
import Presentation
import SwiftUI

/// A page to browse: a large preview of the title under the focus, and
/// under it the rows to move through. Once the focus has rested on a
/// title, its trailer plays without sound in the large picture
/// (`TrailerModel` says when; nothing plays while a page is over this
/// one). The tabs stay over the page while
/// the focus is in its first row, and go once it is further down; Menu
/// brings it back up from there. Where the tabs are gone the side bar
/// stands at the left edge (`SideBar`), one press to the left of a
/// row's first card.
struct BrowseView: View {
    @Environment(\.phrases) private var phrases
    @State private var model: BrowseModel
    @State private var trailers: TrailerModel
    @Environment(\.openRoute) private var openRoute
    @Environment(\.openSection) private var openSection
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.isUnderAPage) private var isUnderAPage
    @Environment(\.scenePhase) private var phase
    /// This tab is the one open (a page may still be over it).
    @State private var isOpen = false
    /// Which card has the focus; nil while it is anywhere else.
    @FocusState private var focused: BrowseCard?
    /// The card that had the focus last. While a menu, a page or the
    /// tabs have it, the system gives it back to this one.
    @State private var last: BrowseCard?
    /// Which of the side bar's entries has the focus; nil while the
    /// focus is anywhere else.
    @FocusState private var sideBarFocus: AppSection?
    /// Where the rows are scrolled back to their beginning.
    @Namespace private var rowsTop

    init(model: BrowseModel, trailers: TrailerModel) {
        _model = State(initialValue: model)
        _trailers = State(initialValue: trailers)
    }

    /// Where the films of whoever is watching stand on their other
    /// devices, where the server keeps it: the rows that show it are
    /// read again once it is in.
    private func lookWhereFilmsStand(anyway: Bool) {
        Task {
            guard await dependencies.lookAtWhereFilmsStand(anyway: anyway) else { return }
            await model.refreshContinuing()
            await model.refreshWatched(lastFocusOn: last)
            await model.refreshBecause(lastFocusOn: last)
        }
        // And what they put on their list or chose there: the row of the
        // list, and the mark on a poster, are read again once it is in.
        Task {
            guard await dependencies.lookAtTheListAndTheChoices(anyway: anyway) else { return }
            model.refreshListed()
        }
    }

    var body: some View {
        ScrollViewReader { scroll in
            page(scroll)
        }
    }

    private func page(_ scroll: ScrollViewProxy) -> some View {
        ZStack(alignment: .topLeading) {
            Backdrop(url: model.preview?.title.backdrop) {
                if let trailer = trailers.playing, trailer.titleID == model.preview?.title.id {
                    TrailerPicture(trailer: trailer) { trailer, played in
                        trailers.ended(trailer, played ? .played : .failed)
                    }
                    .id(trailer)
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: trailers.playing)
            VStack(alignment: .leading, spacing: 0) {
                HeroInfo(preview: model.preview)
                    // For a test to tell the pages apart: their rows' headings can be the same.
                    .accessibilityIdentifier("browse.hero.\(model.section.logName.lowercased())")
                    .frame(height: Layout.hero, alignment: .bottomLeading)
                    .padding(.leading, Layout.gutter)
                    .padding(.bottom, 28)
                rows(scroll)
            }
            .ignoresSafeArea()
            if model.showsSideBar(lastFocusOn: last) {
                SideBar(current: model.section, viewer: dependencies.profiles.viewer, focus: $sideBarFocus,
                        press: { pressed($0, scroll) }, leave: backToTheRows)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.showsSideBar(lastFocusOn: last))
        .task { await model.refreshContinuing() }
        .task { await model.loadServices() }
        // Which rows the catalogue has for this page is the catalogue's
        // to say, where the server keeps one: asked once.
        .task { await model.lookForShelves() }
        .onAppear {
            model.refreshListed()
            Task { await model.refreshContinuing() }
            Task { await model.refreshArrived() }
            Task { await model.refreshRows(lastFocusOn: last) }
            Task { await model.refreshCharts(lastFocusOn: last) }
            Task { await model.refreshServices(lastFocusOn: last) }
            Task { await model.refreshWatched(lastFocusOn: last) }
            Task { await model.refreshBecause(lastFocusOn: last) }
            Task { await dependencies.lookAtWhoWatches() }
            // What whoever is watching played on other devices, where
            // their profile shares its history: the rows that show it
            // are read again once it is in.
            Task {
                guard await dependencies.bringFromElsewhere() else { return }
                await model.refreshContinuing()
                await model.refreshWatched(lastFocusOn: last)
                await model.refreshBecause(lastFocusOn: last)
            }
            lookWhereFilmsStand(anyway: true)
            trailers.show(model.preview?.trailerTitle)
            isOpen = true
            trailers.page(isOnScreen: !isUnderAPage)
        }
        // A page over this one (a title's, a play) or another tab:
        // nothing plays here meanwhile, whatever the picture comes to show.
        .onDisappear {
            isOpen = false
            trailers.page(isOnScreen: false)
        }
        .onChange(of: isUnderAPage) { _, under in trailers.page(isOnScreen: isOpen && !under) }
        // The app is in front again: what was left on another device
        // meanwhile is asked for at once.
        .onChange(of: phase) { before, now in
            if now == .active, before != .active, !isUnderAPage { lookWhereFilmsStand(anyway: true) }
        }
        // And now and again while the page shows: the server is asked
        // what changed, and no connection to it is held open.
        .task(id: isUnderAPage) {
            guard !isUnderAPage else { return }
            while (try? await Task.sleep(for: .seconds(60))) != nil {
                lookWhereFilmsStand(anyway: false)
            }
        }
        .onChange(of: model.preview?.trailerTitle) { _, title in trailers.show(title) }
        .onChange(of: focused) { _, now in
            if let now { last = now }
        }
        .toolbar(model.showsTabs(lastFocusOn: last) ? .visible : .hidden, for: .tabBar)
        // A card that left its row (taken out by its menu, or by a page
        // opened from it) cannot have the focus, or get it back: the
        // system then leaves it on nothing. Its heir takes it.
        .onChange(of: model.titleIDs(in: .arrived)) { before, _ in handOver(from: .arrived, leaving: before) }
        .onChange(of: model.titleIDs(in: .continuing)) { before, _ in handOver(from: .continuing, leaving: before) }
        .onChange(of: model.titleIDs(in: .list)) { before, _ in handOver(from: .list, leaving: before) }
    }

    private func handOver(from row: BrowseCard.Row, leaving before: [String]?) {
        guard let last, last.row == row, let before, let heir = model.heir(of: last, leaving: before) else { return }
        // Asked again until it holds, for a second and a half: while a
        // menu is closing the system takes no such request, and says
        // nothing (seen in the simulator). A focus that
        // has landed anywhere ends it.
        Task { @MainActor in
            for _ in 0..<8 where focused == nil {
                focused = heir
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    /// A press on one of the side bar's entries.
    private func pressed(_ entry: AppSection, _ scroll: ScrollViewProxy) {
        switch model.sideBar(pressed: entry) {
        case .backToTheTop:
            backToTheTop(scroll)?()
        case .open(let section):
            // The page is left at its top, with its tabs: somebody who
            // comes back to it by the tabs would otherwise see them go
            // from under the focus.
            scroll.scrollTo(rowsTop, anchor: .top)
            last = nil
            openSection(section)
        }
    }

    /// Right or Menu in the side bar: the focus goes back to the card it
    /// came from, not to whichever card is nearest.
    private func backToTheRows() {
        guard let last else { return }
        Task { @MainActor in
            for _ in 0..<8 where focused != last {
                focused = last
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
    }

    /// Menu, further down than the first row: back to the page's first
    /// card, where the tabs are again. Nil in the first row, where Menu
    /// is the system's (it goes to the tabs).
    private func backToTheTop(_ scroll: ScrollViewProxy) -> (() -> Void)? {
        // Also from a card the page does not name by a title, and
        // which `focused` therefore does not know: the row it is in is
        // the row of the card before it.
        guard let top = model.top(from: focused ?? last) else { return nil }
        return {
            withAnimation(.easeInOut(duration: 0.3)) { scroll.scrollTo(rowsTop, anchor: .top) }
            // The first row may have to be drawn again before one of
            // its cards can take the focus.
            Task { @MainActor in
                for _ in 0..<8 where focused != top {
                    focused = top
                    try? await Task.sleep(for: .milliseconds(150))
                }
            }
        }
    }

    @ViewBuilder
    private func rows(_ scroll: ScrollViewProxy) -> some View {
        if let problem = model.problem {
            StatusNote(kind: .message, headline: model.problemHeadline, detail: problem,
                       retry: { Task { await model.retry() } })
        } else {
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 34) {
                    Color.clear.frame(height: 0).id(rowsTop)
                    if !model.arrived.isEmpty {
                        ShelfRow(heading: model.arrivedHeading, titles: model.arrived, focus: { model.focus($0) },
                                 identifier: "browse.herenow", isListed: model.isOnMyList, toggleListed: model.toggleMyList,
                                 marksListed: true, cards: (.arrived, $focused))
                    }
                    if !model.continuing.isEmpty {
                        ContinueRow(heading: model.continueHeading, viewer: dependencies.profiles.viewer,
                                    items: model.continuing, focus: model.focus, forget: { item in
                            Task { await model.forget(item) }
                        }, focused: $focused)
                    }
                    if let collection = model.collection { row(collection, identifier: "browse.collection") }
                    if model.hasTiles {
                        ServiceRow(tiles: model.services, focus: model.focus, watched: model.watched, focusWatched: model.focus,
                                   hasHistory: model.hasHistoryTile, focusHistory: model.focusHistoryTile, focused: $focused)
                    }
                    if !model.listed.isEmpty {
                        ShelfRow(heading: model.listHeading, titles: model.listed, focus: { model.focus($0) }, identifier: "browse.mylist",
                                 isListed: model.isOnMyList, toggleListed: model.toggleMyList,
                                 more: model.listHasMore ? (phrases.browse.seeAll, { openRoute(.myList) }) : nil,
                                 cards: (.list, $focused))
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
                            .accessibilityIdentifier("browse.notice")
                    }
                }
                .padding(.top, 14)
                .padding(.bottom, 80)
            }
            .onExitCommand(perform: backToTheTop(scroll))
        }
    }

    private func row(_ shelf: Shelf, identifier: String? = nil) -> ShelfRow {
        ShelfRow(heading: shelf.name, titles: model.titles(on: shelf),
                 focus: { model.focus($0, notHere: model.isNotHere($0, on: shelf)) },
                 isNotHere: { model.isNotHere($0, on: shelf) },
                 identifier: identifier, isListed: model.isOnMyList, toggleListed: model.toggleMyList, marksListed: true,
                 describe: shelf.query.isTheServers ? { await model.describe($0, on: shelf) } : nil,
                 cards: (.shelf(shelf.query), $focused))
    }
}

/// The preview at the top of a browse page: what the focused title is.
private struct HeroInfo: View {
    @Environment(\.phrases) private var phrases
    let preview: BrowseModel.Preview?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let service = preview?.service {
                // A streaming service's tile has the focus: the
                // service by its name, and what its page holds.
                Text(service.name)
                    .font(.system(size: 76, weight: .heavy))
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.6), radius: 12, y: 4)
                Text(phrases.browse.trendingNow)
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Text(service.leadNames)
                    .font(.system(size: 27))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
                    .frame(maxWidth: 820, alignment: .leading)
            } else if let watched = preview?.watched {
                // The tile of what was finished has the focus: its
                // page by its name, how much it holds, and the ones
                // finished last.
                Text(phrases.browse.watchedTitles)
                    .font(.system(size: 76, weight: .heavy))
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.6), radius: 12, y: 4)
                Text(phrases.browse.finishedOnThisDevice)
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Text(watched.leadNames)
                    .font(.system(size: 27))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
                    .frame(maxWidth: 820, alignment: .leading)
            } else if preview?.history == true {
                // The tile of the plays' history has the focus: its page
                // by its name, and what it holds.
                Text(phrases.history.history)
                    .font(.system(size: 76, weight: .heavy))
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.6), radius: 12, y: 4)
                Text(phrases.history.whatWasPlayedAndWhere)
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
            } else if let preview {
                TitleLogo(title: preview.title)
                    .id(preview.title.id)
                MetaLine(title: preview.title)
                if let caption = preview.caption {
                    Label(caption, systemImage: "play.fill")
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundStyle(Brand.accent)
                }
                if preview.notHere {
                    Label(phrases.browse.notHereYet, systemImage: "clock")
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }
                if let overview = preview.title.overview {
                    Text(overview)
                        .font(.system(size: 27))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(3)
                        .frame(maxWidth: 820, alignment: .leading)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: preview)
    }
}
