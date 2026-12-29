import Domain
import Presentation
import SwiftUI

/// The app once it has a server: the tabs, and the pages pushed over them.
struct MainView: View {
    /// The tabs are the app's sections, in their order.
    typealias Section = AppSection

    let link: ServerLink
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases
    @State private var path: [Route]
    @State private var section: Section

    init(link: ServerLink, opening: [Route], on section: Section) {
        self.link = link
        _path = State(initialValue: opening)
        _section = State(initialValue: section)
    }

    var body: some View {
        NavigationStack(path: $path) {
            TabView(selection: $section) {
                // The search and the settings are their symbols without a
                // word, as anywhere: seven tabs with their words are wider
                // than the bar, and the last one's name was cut off (seen
                // in the simulator). The side bar says both.
                Tab(value: Section.search) {
                    SearchView(model: dependencies.searchModel(), launchQuery: dependencies.options.search)
                } label: {
                    Image(systemName: Section.search.symbol)
                        .accessibilityLabel(name(.search))
                }
                Tab(name(.home), systemImage: Section.home.symbol, value: Section.home) {
                    BrowseView(model: dependencies.browseModel(.home, on: link), trailers: dependencies.trailerModel(on: link))
                }
                Tab(name(.series), systemImage: Section.series.symbol, value: Section.series) {
                    BrowseView(model: dependencies.browseModel(.series, on: link), trailers: dependencies.trailerModel(on: link))
                }
                Tab(name(.films), systemImage: Section.films.symbol, value: Section.films) {
                    BrowseView(model: dependencies.browseModel(.films, on: link), trailers: dependencies.trailerModel(on: link))
                }
                Tab(name(.anime), systemImage: Section.anime.symbol, value: Section.anime) {
                    BrowseView(model: dependencies.browseModel(.anime, on: link), trailers: dependencies.trailerModel(on: link))
                }
                Tab(value: Section.settings) {
                    SettingsView()
                } label: {
                    Image(systemName: Section.settings.symbol)
                        .accessibilityLabel(name(.settings))
                }
                // Who is watching, by name and picture once there is
                // more than one.
                Tab(value: Section.profiles) {
                    ProfilesPage(onChosen: { section = .home })
                } label: {
                    if let viewer = dependencies.profiles.viewer, let picture = ProfilePicture.tabImage(of: viewer) {
                        Label { Text(viewer.name) } icon: { Image(uiImage: picture) }
                    } else {
                        Label(name(.profiles), systemImage: Section.profiles.symbol)
                    }
                }
            }
            // Menu, where the page under the focus has no use of its own
            // for it: the home page from every other section. On the
            // home page there is no handler, and the system leaves the
            // app.
            .onExitCommand(perform: section.menuLeadsTo == nil ? nil : { backHome() })
            .environment(\.isUnderAPage, !path.isEmpty)
            .navigationDestination(for: Route.self) { page(for: $0) }
        }
        .environment(\.openRoute, OpenRoute(push: { path.append($0) }, swap: { route in
            if !path.isEmpty { path.removeLast() }
            path.append(route)
        }))
        .environment(\.openSection, OpenSection(open: { section = $0 }))
        // A card of the Apple TV's home screen was pressed: its play or
        // its page takes the place of whatever stood over the tabs. A
        // play of the same thing left paused there is started again
        // rather than left paused: a press plays.
        .onOpenURL { url in
            let routes = dependencies.routes(opening: url)
            guard !routes.isEmpty else { return }
            if path == routes {
                path = []
                Task { path = routes }
            } else {
                path = routes
            }
        }
        .whenTheAppIsLeft {
            dependencies.display.appWasLeft()
            await dependencies.refreshWhatTheHomeScreenShows()
        }
        // A guest is told, once, what the server they play from keeps
        // of them: the same sentence the page their link opened said.
        .alert(phrases.profiles.whatThisServerKeeps, isPresented: Binding(get: { dependencies.profiles.tellsAGuest },
                                                                          set: { if !$0 { dependencies.profiles.guestWasTold() } })) {
            Button(phrases.profiles.understood) { dependencies.profiles.guestWasTold() }
        } message: {
            Text(phrases.profiles.keepsOfAGuest)
        }
    }

    private func backHome() {
        if let home = dependencies.menu(on: section) { section = home }
    }

    private func name(_ section: Section) -> String {
        section.name(in: phrases.sections)
    }

    @ViewBuilder
    private func page(for route: Route) -> some View {
        switch route {
        case .title(let title):
            TitlePage(model: dependencies.titleModel(for: title, on: link), trailers: dependencies.trailerModel(on: link))
        case .versions(let title, let episode):
            VersionsPage(title: title, episode: episode,
                         model: dependencies.streamsModel(for: episode?.playable ?? .film(titleID: title.id), on: link))
        case .play(let intent):
            PlayPage(launch: dependencies.launchModel(for: intent, on: link), link: link)
                .id(intent)
        case .trailer(let trailer, let name):
            TrailerPage(model: dependencies.trailerPageModel(for: trailer, name: name))
        case .myList:
            MyListPage(model: dependencies.myListModel())
        case .service(let chart):
            BrowseView(model: dependencies.browseModel(.service(chart), on: link), trailers: dependencies.trailerModel(on: link))
                .toolbar(.hidden, for: .navigationBar)
        case .watched:
            WatchedPage(model: dependencies.watchedModel())
        case .history:
            if let model = dependencies.historyModel() {
                HistoryPage(model: model)
            } else {
                // The server that is open keeps none: nothing leads here.
                StatusNote(kind: .message, headline: phrases.history.nothingPlayedYet)
            }
        case .subtitles:
            SubtitleStylePage(model: dependencies.subtitleStyleModel())
        }
    }
}
