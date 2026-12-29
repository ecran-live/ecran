import Foundation

/// An address that opens the app at one thing, from outside it: a card
/// on the Apple TV's home screen is pressed.
///
///     ecran://play/series/tt2359704:6:5    plays that episode
///     ecran://play/movie/tt0083658         plays that film
///     ecran://title/series/tt2359704       the title's page
///
/// It names a title by its id and nothing else: no server, no token.
public enum AppLink: Hashable, Sendable {
    case play(Playable)
    /// A title's page; `isSeries` says which kind the catalogue is asked for.
    case title(id: String, isSeries: Bool)

    public static let scheme = "ecran"

    /// The page of the title a film or an episode belongs to.
    public static func title(of playable: Playable) -> AppLink {
        switch playable {
        case .film(let id): return .title(id: id, isSeries: false)
        case .episode(let id, _, _): return .title(id: id, isSeries: true)
        }
    }

    public var url: URL? {
        switch self {
        case .play(.film(let id)): return URL(string: "\(Self.scheme)://play/movie/\(id)")
        case .play(.episode(let id, let season, let number)):
            return URL(string: "\(Self.scheme)://play/series/\(id):\(season):\(number)")
        case .title(let id, let isSeries): return URL(string: "\(Self.scheme)://title/\(isSeries ? "series" : "movie")/\(id)")
        }
    }

    /// Nil for anything that is not exactly one of the three shapes.
    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme, let action = url.host else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        guard parts.count == 2 else { return nil }
        let named = parts[1].split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard let id = named.first, Title.isServable(id: id) else { return nil }
        switch (action, parts[0], named.count) {
        case ("play", "movie", 1): self = .play(.film(titleID: id))
        case ("play", "series", 3):
            guard let season = Int(named[1]), let number = Int(named[2]), season >= 0, number > 0 else { return nil }
            self = .play(.episode(seriesID: id, season: season, number: number))
        case ("title", "movie", 1): self = .title(id: id, isSeries: false)
        case ("title", "series", 1): self = .title(id: id, isSeries: true)
        default: return nil
        }
    }
}
