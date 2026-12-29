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
    /// One streaming service's own page, opened from its tile on the
    /// home page: what is trending there, its series and its films.
    case service(Chart)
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

    /// The pages of one kind lead with the charts: a row for each
    /// service. The home page has the services as one row of tiles
    /// instead, each opening the service's own page, which has its series
    /// in one row and its films in another; and under the tiles the rows
    /// of the titles like what was watched, which the page makes itself
    /// (`BrowseModel`), so none is listed here. What the catalogue ranks
    /// (popular, new, best rated, trending, the genres) the catalogue
    /// names itself (`rows(named:on:)`): the app lists none of its own.

    /// The page's rows that are no catalogue's to rank: the charts'.
    static func chartRows(for page: BrowsePage) -> [Row] {
        switch page {
        case .home, .anime:
            return []
        case .service(let chart):
            return [Row(.trending(.series, on: chart), ShelfQuery(chart: chart, kind: .series)),
                    Row(.trending(.films, on: chart), ShelfQuery(chart: chart, kind: .film))]
        case .series:
            return charts(of: .series)
        case .films:
            return charts(of: .film)
        }
    }

    /// The page a catalogue is asked the rows of; nil for a page that
    /// has none of a catalogue's.
    static func asked(for page: BrowsePage) -> ShelfPage? {
        switch page {
        case .home: return .home
        case .series: return .series
        case .films: return .films
        case .anime: return .anime
        case .service: return nil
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

    /// The charts' rows of one kind, in their order: each service.
    private static func charts(of kind: Title.Kind) -> [Row] {
        Chart.services.map { Row(.service($0), ShelfQuery(chart: $0, kind: kind)) }
    }
}
