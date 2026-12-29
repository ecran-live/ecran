import Domain
import Presentation
import SwiftUI

/// The app once it has a server: the side bar down the window's left
/// edge (the search, the sections, the list), and beside it the page of
/// what is open there, with the pages opened from it over it (a title's,
/// what was finished), each with its way back. A play takes the window
/// whole, and the library is under it as it was left.
struct MainView: View {
    let link: ServerLink
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases
    /// What the side bar has open beside it.
    @State private var open = SideBarEntry.section(.home)
    /// The pages open over that one; the last one shows.
    @State private var path: [Route] = []
    /// What plays, and has the window; nil: the library has it.
    @State private var playing: PlayIntent?
    /// The versions somebody asked for from the library, listed over it.
    @State private var versions: VersionsOf?
    /// The menu bar asked for the search.
    @State private var asksForSearch = false

    var body: some View {
        ZStack {
            NavigationSplitView {
                SideBar(open: $open, asksForSearch: $asksForSearch, link: link, search: dependencies.searchModel()) {
                    // The search is wanted: its page, with nothing over it.
                    open = .section(.search)
                    path = []
                }
                .navigationSplitViewColumnWidth(min: 200, ideal: 226, max: 280)
                // The side bar's own button leaves the window's bar
                // under a play: said on the side bar itself, which is
                // where the system takes it from.
                .toolbar(removing: playing == nil ? nil : .sidebarToggle)
            } detail: {
                NavigationStack(path: $path) {
                    first
                        .id(open)
                        .navigationDestination(for: Route.self) { page(for: $0) }
                }
            }
            // Kept as it is under a play, and out of its way: nothing of
            // it shows or takes a click. The window's bar itself stays:
            // with it the window is still closed, made small and moved
            // while a film plays.
            .opacity(playing == nil ? 1 : 0)
            .allowsHitTesting(playing == nil)
            .accessibilityHidden(playing != nil)
            if let playing {
                PlayPage(launch: dependencies.launchModel(for: playing, on: link), link: link,
                         leave: { self.playing = nil }, follow: { self.playing = $0 })
                    .id(playing)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: playing)
        // Another entry of the side bar is another page: what was open
        // over the one before does not stand over it.
        .onChange(of: open) { path = [] }
        // A version chosen from the library is played: nothing plays yet.
        .sheet(item: $versions) { asked in
            VersionsSheet(of: asked, model: dependencies.streamsModel(for: asked.playable, on: link),
                          close: { versions = nil }) { row in
                versions = nil
                playing = PlayIntent(title: asked.title, episode: asked.episode, row: row)
            }
        }
        // The menu bar's sections and its search are the library's: not
        // under a play. Its way back: while a page is open over the
        // side bar's own.
        .focusedSceneValue(\.libraryEntry, playing == nil ? $open : nil)
        .focusedSceneValue(\.asksForSearch, playing == nil ? $asksForSearch : nil)
        .focusedSceneValue(\.openPages, playing == nil && !path.isEmpty ? $path : nil)
        .focusedSceneValue(\.keepsAHistory, dependencies.keepsAHistory)
        .environment(\.startPlay, StartPlay { playing = $0 })
        .environment(\.openPage, OpenPage { path.append($0) })
        .environment(\.openVersions, OpenVersions { versions = $0 })
        .environment(\.posterVerbs, PosterVerbs(play: { play($0) }, versions: { listVersions(of: $0) }))
        .environment(\.isUnderAPlay, playing != nil)
        // A guest is told, once, what the server they play from keeps
        // of them: the same sentence the page their link opened said.
        .alert(phrases.profiles.whatThisServerKeeps, isPresented: Binding(get: { dependencies.profiles.tellsAGuest },
                                                                          set: { if !$0 { dependencies.profiles.guestWasTold() } })) {
            Button(phrases.profiles.understood) { dependencies.profiles.guestWasTold() }
        } message: {
            Text(phrases.profiles.keepsOfAGuest)
        }
    }

    /// The page of what the side bar has open.
    @ViewBuilder
    private var first: some View {
        switch open {
        case .myList:
            MyListPage(model: dependencies.myListModel())
        case .history:
            if let model = dependencies.historyModel() {
                HistoryPage(model: model)
            } else {
                // The server that is open keeps none: nothing leads here.
                ProblemNote(headline: phrases.history.nothingPlayedYet)
            }
        case .section(.search):
            SearchPage(model: dependencies.searchModel())
        case .section(let section):
            BrowseView(model: dependencies.browseModel(Self.page(of: section), on: link))
        }
    }

    /// The page to browse that a section opens.
    private static func page(of section: AppSection) -> BrowsePage {
        switch section {
        case .series: return .series
        case .films: return .films
        case .anime: return .anime
        case .home, .search, .settings, .profiles: return .home
        }
    }

    @ViewBuilder
    private func page(for route: Route) -> some View {
        switch route {
        case .title(let title):
            TitlePage(model: dependencies.titleModel(for: title, on: link))
        case .watched:
            WatchedPage(model: dependencies.watchedModel())
        }
    }

    /// "Play" on a poster: what its title's page would play.
    private func play(_ title: Title) {
        let page = dependencies.titleModel(for: title, on: link)
        Task {
            if let intent = await page.intentOnceKnown() { playing = intent }
        }
    }

    /// "Versions…" on a poster: the versions of what its Play would play.
    private func listVersions(of title: Title) {
        let page = dependencies.titleModel(for: title, on: link)
        Task {
            if let asked = await page.versionsOnceKnown() { versions = asked }
        }
    }
}
