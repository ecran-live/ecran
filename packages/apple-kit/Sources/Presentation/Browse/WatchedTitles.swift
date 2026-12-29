import Domain
import Foundation

/// The titles whoever is watching has finished, as the server says
/// them: a film played to its credits, and a series whose last episode
/// shown so far was. A title is either here or under "Continue
/// watching", never both.
public struct WatchedTitles: Equatable, Sendable {
    /// Each kind with the one finished last first.
    public let films: [Title]
    public let series: [Title]
    /// Both kinds together, the one finished last first.
    public let newest: [Title]

    public init(films: [Title] = [], series: [Title] = [], newest: [Title]? = nil) {
        self.films = films
        self.series = series
        self.newest = newest ?? films + series
    }

    public var isEmpty: Bool { newest.isEmpty }

    /// What was finished as a server says it, the one finished last
    /// first: each title as it is said, and none worked out. A film the
    /// catalogue has no name for is drawn by the name this device's
    /// history has of it, and is left out where it has none.
    init(said titles: [Title], known entries: [WatchEntry]) {
        let named = titles.compactMap { title -> Title? in
            guard title.name.isEmpty else { return title }
            return entries.first { $0.title?.id == title.id && $0.title?.name.isEmpty == false }?.title
        }
        self.init(films: named.filter { $0.kind == .film }, series: named.filter { $0.kind == .series }, newest: named)
    }
}

/// The home page's tile of what was finished, in its row of tiles. It
/// opens its page only when pressed: the page of them (`WatchedModel`).
/// There is no tile while nothing was finished.
public struct WatchedTile: Equatable, Sendable {
    public let films: Int
    public let series: Int
    /// The ones finished last: the first is the picture behind the
    /// preview, the first few are named in it. Never empty.
    public let leads: [Title]

    /// How many of them the preview names.
    public static let named = 4

    public init?(of watched: WatchedTitles) {
        guard !watched.isEmpty else { return nil }
        films = watched.films.count
        series = watched.series.count
        leads = Array(watched.newest.prefix(Self.named))
    }

    /// What the tile is called among the row's cards.
    public static let cardID = "watched"

    /// The tile's card among the page's cards.
    public var card: BrowseCard { BrowseCard(row: .tiles, titleID: Self.cardID) }

    public var leadNames: String {
        leads.map(\.name).joined(separator: " · ")
    }
}
