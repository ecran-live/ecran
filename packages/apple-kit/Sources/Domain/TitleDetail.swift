import Foundation

/// One episode of a series.
public struct Episode: Identifiable, Hashable, Sendable {
    public let seriesID: String
    /// 0 is the catalogue's season of specials.
    public let season: Int
    public let number: Int
    public let name: String?
    public let overview: String?
    public let aired: Date?
    public let still: URL?

    public init(seriesID: String, season: Int, number: Int, name: String? = nil,
                overview: String? = nil, aired: Date? = nil, still: URL? = nil) {
        self.seriesID = seriesID
        self.season = season
        self.number = number
        self.name = name
        self.overview = overview
        self.aired = aired
        self.still = still
    }

    public var id: String { "\(season):\(number)" }
    public var playable: Playable { .episode(seriesID: seriesID, season: season, number: number) }

    /// An episode with no date is taken as aired: the server decides what
    /// exists, not the catalogue's calendar.
    public func hasAired(by now: Date) -> Bool {
        aired.map { $0 <= now } ?? true
    }

    /// "S10 · E1"; a special is "Special 1".
    public var place: String { season == 0 ? "Special \(number)" : "S\(season) · E\(number)" }

    /// What the player and the system call it: "Friends · S10 · E1".
    public func heading(in series: Title) -> String {
        series.name.isEmpty ? place : "\(series.name) · \(place)"
    }
}

public struct Season: Identifiable, Hashable, Sendable {
    public let number: Int
    public let episodes: [Episode]

    public init(number: Int, episodes: [Episode]) {
        self.number = number
        self.episodes = episodes
    }

    public var id: Int { number }
    public var isSpecials: Bool { number == 0 }
}

/// A title's own page: what the catalogue says about it, and for a series
/// its episodes.
public struct TitleDetail: Equatable, Sendable {
    public let title: Title
    public let overview: String?
    /// As the catalogue words it: "22 min".
    public let runtime: String?
    public let rating: String?
    public let genres: [String]
    public let backdrop: URL?
    /// The first few names the catalogue lists.
    public let cast: [String]
    /// Who directed it and who wrote it, as the catalogue lists them.
    public let directors: [String]
    public let writers: [String]
    /// When it was first shown.
    public let released: Date?
    /// Where it was made, as the catalogue words it: "Japan, United States".
    public let country: String?
    /// As the catalogue words it: "Nominated for 2 Oscars. 16 wins & 22 nominations total".
    public let awards: String?
    public let episodes: [Episode]

    public init(title: Title, overview: String? = nil, runtime: String? = nil, rating: String? = nil,
                genres: [String] = [], backdrop: URL? = nil, cast: [String] = [], directors: [String] = [],
                writers: [String] = [], released: Date? = nil, country: String? = nil, awards: String? = nil,
                episodes: [Episode] = []) {
        self.title = title
        self.overview = overview
        self.runtime = runtime
        self.rating = rating
        self.genres = genres
        self.backdrop = backdrop
        self.cast = cast
        self.directors = directors
        self.writers = writers
        self.released = released
        self.country = country
        self.awards = awards
        self.episodes = episodes
    }

    /// Seasons in order, the specials after the last one; episodes in
    /// order inside each.
    public var seasons: [Season] {
        Dictionary(grouping: episodes, by: \.season)
            .map { Season(number: $0.key, episodes: $0.value.sorted { $0.number < $1.number }) }
            .sorted { a, b in
                if a.isSpecials != b.isSpecials { return b.isSpecials }
                return a.number < b.number
            }
    }
}
