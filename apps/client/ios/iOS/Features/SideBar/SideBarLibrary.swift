import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The library where it is wide: the side bar down the left edge, as on
/// a Mac (the brand's word, the search, the sections and the list to
/// choose, and at its foot who is watching and the way to the
/// settings), and beside it the page of what is open there, with the
/// pages opened from it over it (a title's), each with its way back.
/// What is typed into the search's field is looked for at once, and
/// what was found takes the place beside the side bar.
struct SideBarLibrary: View {
    @Binding var open: LibraryEntry
    /// The pages open over the one beside the side bar.
    @Binding var path: [Route]
    /// A menu asked for the search: its field takes the keys.
    @Binding var asksForSearch: Bool
    let link: ServerLink
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies
    @State private var columns = NavigationSplitViewVisibility.all

    /// The section the page beside the side bar shows; Home's under
    /// the search.
    private var section: AppSection {
        if case .section(let section) = open, section != .search { return section }
        return .home
    }

    var body: some View {
        // The page is made first: the root learns from it which server
        // the library is open on, and so whether that one keeps a history.
        let browse = dependencies.browseModel(LibraryEntry.page(of: section), on: link)
        NavigationSplitView(columnVisibility: $columns) {
            List(selection: Binding(get: { open }, set: { if let chosen = $0 { open = chosen } })) {
                ForEach(LibraryEntry.browsed, id: \.self) { entry in
                    Label(entry.name(in: phrases.sections), systemImage: entry.symbol)
                        .tag(LibraryEntry.section(entry))
                        .accessibilityIdentifier("sidebar.section")
                        .accessibilityAddTraits(open == .section(entry) ? .isSelected : [])
                }
                Label(phrases.browse.myList, systemImage: "plus")
                    .tag(LibraryEntry.myList)
                    .accessibilityIdentifier("sidebar.mylist")
                    .accessibilityAddTraits(open == .myList ? .isSelected : [])
                // Where the server keeps the plays of its people.
                if dependencies.keepsAHistory {
                    Label(phrases.history.history, systemImage: "clock.arrow.circlepath")
                        .tag(LibraryEntry.history)
                        .accessibilityIdentifier("sidebar.history")
                        .accessibilityAddTraits(open == .history ? .isSelected : [])
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) { head }
            .safeAreaInset(edge: .bottom, spacing: 0) { foot }
            .background(Brand.ground.ignoresSafeArea())
            .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 300)
            .toolbar(.hidden, for: .navigationBar)
        } detail: {
            // The page beside the side bar is drawn by its own width and
            // height, whatever the window's: a phone's sizes where it has
            // a phone's room.
            GeometryReader { place in
            NavigationStack(path: $path) {
                Group {
                    switch open {
                    case .myList:
                        MyListPage(model: dependencies.myListModel())
                    case .history:
                        if let played = dependencies.historyModel() {
                            HistoryPage(model: played)
                        } else {
                            // The server that is open keeps none: nothing leads here.
                            ProblemNote(headline: phrases.history.nothingPlayedYet)
                        }
                    case .section(.search):
                        SearchPage(model: dependencies.searchModel())
                    case .section:
                        BrowseView(model: browse)
                            .id(section)
                    }
                }
                .tint(Brand.accent)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { RoutePage(route: $0, link: link) }
            }
            .waysBackInWhite()
            .environment(\.layout, Layout.beside(width: place.size.width).fitted(toHeight: place.size.height))
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 14) {
            BrandWord()
                .fill(.white)
                .frame(width: 19 * BrandWord.proportion, height: 19)
                .accessibilityLabel("Ecran")
                .clearOfTheWindowsButtons(from: 20)
            SearchField(model: dependencies.searchModel(), isAskedFor: $asksForSearch) {
                // The search is wanted: its page, with nothing over it.
                open = .section(.search)
                path = []
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    /// Who is watching, as a button the whole foot wide: behind it, the
    /// profiles to choose and the way to the settings.
    private var foot: some View {
        let current = dependencies.profiles.current
        return VStack(spacing: 10) {
            Divider()
            WhoIsWatching {
                HStack(spacing: 10) {
                    ProfilePicture(name: current.name, colour: current.colour, picture: current.picture, size: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(dependencies.profiles.viewerName ?? current.name)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        // In white, dimmed: a menu's own tint would draw
                        // what is no name in the brand's violet.
                        Text(phrases.profiles.whosWatching)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: AppSection.settings.symbol)
                        .foregroundStyle(.white.opacity(0.55))
                }
                .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}
