import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The library where it is narrow: a bar of tabs at the foot (Home, My
/// List, History where the server keeps one, and the search apart at
/// its end), and Home's three kinds as chips at its head. A page that
/// is opened from a tab's own (a title's, the settings) is pushed over
/// it, the tabs still at the foot; **a tap on the tab that is open
/// leads back to its first page**.
struct TabsLibrary: View {
    @Binding var open: LibraryEntry
    /// The pages open over the tab that shows.
    @Binding var path: [Route]
    /// A menu asked for the search: its tab, and its field takes the keys.
    @Binding var asksForSearch: Bool
    let link: ServerLink
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies
    /// The section Home's tab was left on, for when the search is left.
    @State private var browsed = AppSection.home

    /// The bar's tabs. Home is the one for every section that is browsed.
    private enum Shown: Hashable {
        case home, myList, history, search
    }

    private var now: Shown {
        switch open {
        case .section(.search): return .search
        case .section: return .home
        case .myList: return .myList
        case .history: return .history
        }
    }

    private var shown: Binding<Shown> {
        Binding {
            now
        } set: { tab in
            // The tab that is open, tapped again: its first page.
            if tab == now {
                path = []
                return
            }
            switch tab {
            case .home: open = .section(browsed)
            case .search: open = .section(.search)
            case .myList: open = .myList
            case .history: open = .history
            }
        }
    }

    /// The pages over one tab's own: the library's, while that tab
    /// shows, and none while it does not, so that a tab out of sight
    /// opens nothing.
    private func pages(over tab: Shown) -> Binding<[Route]> {
        Binding(get: { now == tab ? path : [] }, set: { if now == tab { path = $0 } })
    }

    var body: some View {
        // The page is made first: the root learns from it which server
        // the library is open on, and so whether that one keeps a history.
        let page = BrowseView(model: dependencies.browseModel(LibraryEntry.page(of: browsed), on: link)) {
            HomeHead(open: $open)
        }
        .id(browsed)
        TabView(selection: shown) {
            Tab(phrases.sections.home, systemImage: AppSection.home.symbol, value: Shown.home) {
                NavigationStack(path: pages(over: .home)) {
                    page
                        .tint(Brand.accent)
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Route.self) { RoutePage(route: $0, link: link) }
                }
                .waysBackInWhite()
            }
            Tab(phrases.browse.myList, systemImage: "plus", value: Shown.myList) {
                NavigationStack(path: pages(over: .myList)) {
                    MyListPage(model: dependencies.myListModel())
                        .tint(Brand.accent)
                        .navigationDestination(for: Route.self) { RoutePage(route: $0, link: link) }
                }
                .waysBackInWhite()
            }
            // Where the server keeps the plays of its people.
            if let played = dependencies.historyModel() {
                Tab(phrases.history.history, systemImage: "clock.arrow.circlepath", value: Shown.history) {
                    NavigationStack(path: pages(over: .history)) {
                        HistoryPage(model: played)
                            .tint(Brand.accent)
                            .navigationDestination(for: Route.self) { RoutePage(route: $0, link: link) }
                    }
                    .waysBackInWhite()
                }
            }
            Tab(value: Shown.search, role: .search) {
                NavigationStack(path: pages(over: .search)) {
                    SearchTab(model: dependencies.searchModel(), isAskedFor: $asksForSearch)
                        .navigationDestination(for: Route.self) { RoutePage(route: $0, link: link) }
                }
                .waysBackInWhite()
            }
        }
        .onChange(of: open, initial: true) { _, entry in
            if case .section(let section) = entry, section != .search { browsed = section }
        }
    }
}

/// The search's own tab: its field at the page's head, where iOS puts
/// one, and under it the search's page.
private struct SearchTab: View {
    @Environment(\.phrases) private var phrases
    let model: SearchModel
    @Binding var isAskedFor: Bool
    @FocusState private var hasTheKeys: Bool

    var body: some View {
        SearchPage(model: model)
            .navigationTitle(phrases.sections.search)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Brand.ground, for: .navigationBar)
            .searchable(text: Binding(get: { model.query }, set: { model.setQuery($0) }),
                        placement: .navigationBarDrawer(displayMode: .always), prompt: phrases.search.searchForATitle)
            .searchFocused($hasTheKeys)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            // Asked for by a menu: the field takes the keys once the tab shows.
            .onChange(of: isAskedFor, initial: true) { _, asked in
                guard asked else { return }
                isAskedFor = false
                hasTheKeys = true
            }
    }
}
