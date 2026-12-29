import Domain
import Foundation
import Phrasebook

/// Which rows each browse page has, top to bottom.
public enum BrowsePage: Hashable, Sendable {
    case home
    case series
    case films
    /// Anime, series and films: animation made in Japan.
    case anime
}

enum BrowseLayout {
    /// A row before it has its words: what is in it, and what is asked
    /// for it.
    struct Row {
        let heading: ShelfHeading
        let query: ShelfQuery

        init(_ heading: ShelfHeading, _ query: ShelfQuery) {
            self.heading = heading
            self.query = query
        }
    }

    /// Rows under their headings in one language.
    static func worded(_ rows: [Row], in browse: any BrowsePhrases = Phrasebook.english.browse) -> [Shelf] {
        rows.map { Shelf(browse.heading($0.heading), $0.query) }
    }

    /// What the catalogue ranks (popular, new, best rated, trending, the
    /// genres) the catalogue names itself (`rows(named:on:)`): the app
    /// lists none of its own. The rows of the titles like what was
    /// watched the home page makes itself (`BrowseModel`), so none is
    /// listed here.

    /// The page a catalogue is asked the rows of.
    static func asked(for page: BrowsePage) -> ShelfPage {
        switch page {
        case .home: return .home
        case .series: return .series
        case .films: return .films
        case .anime: return .anime
        }
    }

    /// The rows a catalogue named for a page, each worded by what it
    /// says it is, and never by the catalogue's word for it. One the
    /// app has no words for is left out; none stands in for another.
    static func rows(named: [ShelfQuery], on page: BrowsePage) -> [Row] {
        named.compactMap { query in heading(of: query, on: page).map { Row($0, query) } }
    }

    /// A page of one kind does not say the kind again ("Popular",
    /// "Comedy"); the anime page says "anime"; any other row says what
    /// it holds ("Popular series", "Comedy films").
    static func heading(of query: ShelfQuery, on page: BrowsePage) -> ShelfHeading? {
        guard let of = query.kind else { return nil }
        let kind: ShelfHeading.Kind = of == .series ? .series : .films
        if query.anime {
            switch (query.order, query.genre) {
            case (.popular, let genre?): return .animeGenre(genre)
            case (.popular, nil): return .popularAnime(kind)
            case (.topRated, nil): return .topRatedAnime(kind)
            default: return nil
            }
        }
        let here = (page == .series && of == .series) || (page == .films && of == .film)
        switch (query.order, query.genre) {
        case (.popular, let genre?): return here ? .genreHere(genre) : .genre(genre, kind)
        case (.popular, nil): return here ? .popularHere : .popular(kind)
        case (.new, nil): return here ? .newThisYear : .new(kind)
        case (.topRated, nil): return here ? .topRatedHere : .topRated(kind)
        case (.trending, nil): return .trendingThisWeek(kind)
        default: return nil
        }
    }
}
