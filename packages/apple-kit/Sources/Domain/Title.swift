import Foundation

/// A series or a film, as a search result shows it.
public struct Title: Identifiable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case series
        case film
    }

    /// The IMDb id (`tt…`): the one id the catalogue and the server share.
    public let id: String
    public let kind: Kind
    public let name: String
    /// As the catalogue words it: "1994", or "1994–2004".
    public let year: String?
    public let poster: URL?
    /// The wide picture behind its page, and its name as artwork (on a
    /// clear ground), where the catalogue has them.
    public let backdrop: URL?
    public let logo: URL?
    public let overview: String?
    /// As the catalogue words it: "8.8".
    public let rating: String?
    public let genres: [String]
    /// The catalogue's name for its trailer (a YouTube id); nil where it
    /// lists none, and for a title read back from what this device kept.
    public let trailer: String?

    public init(id: String, kind: Kind, name: String, year: String? = nil, poster: URL? = nil,
                backdrop: URL? = nil, logo: URL? = nil, overview: String? = nil, rating: String? = nil,
                genres: [String] = [], trailer: String? = nil) {
        self.id = id
        self.kind = kind
        self.name = name
        self.year = year
        self.poster = poster
        self.backdrop = backdrop
        self.logo = logo
        self.overview = overview
        self.rating = rating
        self.genres = genres
        self.trailer = trailer
    }

    /// The server serves IMDb ids only.
    public static func isServable(id: String) -> Bool {
        id.hasPrefix("tt") && id.count > 2 && id.dropFirst(2).allSatisfy(\.isASCIIDigit)
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}

/// What one search found, each kind in the catalogue's own order.
public struct SearchResults: Equatable, Sendable {
    public let series: [Title]
    public let films: [Title]

    public init(series: [Title], films: [Title]) {
        self.series = series
        self.films = films
    }

    public var isEmpty: Bool { series.isEmpty && films.isEmpty }
}
