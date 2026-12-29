import Presentation

/// What the library has open: one of the app's sections, the list of
/// whoever is watching, or the history of their plays. The tabs at an
/// iPhone's foot and the side bar on an iPad lead to the same ones, so
/// what is open stays open when a window is made wider or narrower.
enum LibraryEntry: Hashable {
    case section(AppSection)
    case myList
    /// The plays of whoever is watching, as the server keeps them.
    case history

    /// The sections that are pages to browse, in the app's order: Home,
    /// and the three kinds it holds.
    static let browsed: [AppSection] = [.home, .series, .films, .anime]
    /// The three kinds: chips at Home's head where there is no side bar.
    static let kinds: [AppSection] = [.series, .films, .anime]

    /// The page to browse that a section opens.
    static func page(of section: AppSection) -> BrowsePage {
        switch section {
        case .series: return .series
        case .films: return .films
        case .anime: return .anime
        case .home, .search, .settings, .profiles: return .home
        }
    }
}
