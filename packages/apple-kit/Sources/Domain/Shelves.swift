import Foundation

/// One row to browse: which titles, in which order. A row of the
/// catalogue's own (what is popular, new, best rated or trending, of one
/// kind), which a server that keeps a catalogue names itself (`named`),
/// a chart's (`Order.chart`: what a list kept elsewhere says is
/// watched now, of one kind or of both), or the titles like one that
/// was watched (`Order.like`: "Because you watched …").
public struct ShelfQuery: Hashable, Sendable {
    public enum Order: Hashable, Sendable {
        /// What people watch now, by the catalogue's own count.
        case popular
        /// The catalogue's best rated.
        case topRated
        /// First shown in this year.
        case new(year: Int)
        /// What people looked at this week.
        case trending
        /// As a chart ranks them. Not the catalogue's to answer.
        case chart(Chart)
        /// The titles like the one with this id, the likeliest first.
        /// Not the catalogue's to answer.
        case like(String)
        /// A row the server brings, by the server's name for it. Not the
        /// catalogue's to answer.
        case server(String)
    }

    /// Series or films; nil: both (a chart's row by turns, the titles
    /// like another as they come).
    public let kind: Title.Kind?
    public let order: Order
    /// One of the catalogue's genres, by the server's word for it; nil
    /// for all of them.
    public let genre: String?
    /// Anime only: what the catalogue files as animation made in Japan.
    public let anime: Bool
    /// The server's own word for the row, where the server's catalogue
    /// named it: its titles are asked for by it, and nothing in it is
    /// read. Nil for a row that is not the catalogue's (a chart's, the
    /// titles like another, a row the server brings).
    public let named: String?

    /// A row a server's catalogue named, with what the server says it is.
    public init(named id: String, kind: Title.Kind, order: Order, genre: String? = nil, anime: Bool = false) {
        self.kind = kind
        self.order = order
        self.genre = genre
        self.anime = anime
        named = id
    }

    /// A chart's row: its titles of one kind, or (nil) of both.
    public init(chart: Chart, kind: Title.Kind? = nil) {
        self.kind = kind
        order = .chart(chart)
        genre = nil
        anime = false
        named = nil
    }

    /// The titles like one that was watched.
    public init(like seed: Title) {
        kind = nil
        order = .like(seed.id)
        genre = nil
        anime = false
        named = nil
    }

    /// A row the server brings: films and series as they come.
    public init(serversRow id: String) {
        kind = nil
        order = .server(id)
        genre = nil
        anime = false
        named = nil
    }

    /// Whether the server brings the row.
    public var isTheServers: Bool {
        if case .server = order { return true }
        return false
    }

    /// Whether the row is of the titles like another.
    public var isLikeAnother: Bool {
        if case .like = order { return true }
        return false
    }

    /// The chart whose row this is; nil for a row of the catalogue's.
    public var chart: Chart? {
        if case .chart(let chart) = order { return chart }
        return nil
    }
}

/// A page whose rows a catalogue may name.
public enum ShelfPage: Hashable, Sendable {
    case home
    case series
    case films
    case anime
}

/// A row of a browse page: its heading, and what fills it.
public struct Shelf: Identifiable, Hashable, Sendable {
    public let name: String
    public let query: ShelfQuery

    public init(_ name: String, _ query: ShelfQuery) {
        self.name = name
        self.query = query
    }

    public var id: ShelfQuery { query }
}
