import Domain
import Foundation

/// How a title is written into the preferences, for the watch history
/// and for a list. Nothing outside this target sees this shape. Its
/// description is left out: it is the one long text, and what the app
/// remembers has to fit tvOS's 500 KB of preferences.
struct TitleWire: Codable {
    var id: String
    var series: Bool
    var name: String
    var year: String?
    var poster: URL?
    var backdrop: URL?
    var logo: URL?
    var rating: String?
    var genres: [String]?

    init(_ title: Title) {
        id = title.id
        series = title.kind == .series
        name = title.name
        year = title.year
        poster = title.poster
        backdrop = title.backdrop
        logo = title.logo
        rating = title.rating
        genres = title.genres.isEmpty ? nil : title.genres
    }

    var title: Title {
        Title(id: id, kind: series ? .series : .film, name: name, year: year, poster: poster,
              backdrop: backdrop, logo: logo, rating: rating, genres: genres ?? [])
    }
}
