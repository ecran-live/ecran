import Foundation

/// A list somebody else keeps of what is watched now on one of the
/// streaming services. The catalogue has no such rows; the server
/// makes them. There was one across the services
/// together, and the ten Netflix itself publishes each week: each was
/// taken off the pages and then out of the server.
///
/// The order here is the order of the services' tiles on the home page
/// and of their rows on Series and on Films.
public enum Chart: String, CaseIterable, Hashable, Sendable {
    case netflix
    case hboMax
    case disneyPlus
    case primeVideo
    case appleTVPlus
    case paramountPlus
    case skyShowtime

    /// The services, each with a tile and a row, in their order.
    public static let services: [Chart] = allCases
}

/// A chart's titles: its series and its films apart, each in the
/// chart's own order.
public struct ChartTitles: Equatable, Sendable {
    public let series: [Title]
    public let films: [Title]
    /// Which of them have nothing to play yet, by their ids: the
    /// server looked, and found no release of them. One the
    /// server has not looked for is not among them.
    public let notHere: Set<String>
    /// Where the service's own name as artwork is (its wordmark), as
    /// the server handed it on; nil where it knows none: the service's
    /// tile then sets its name in type.
    public let logo: URL?

    public init(series: [Title], films: [Title], notHere: Set<String> = [], logo: URL? = nil) {
        self.series = series
        self.films = films
        self.notHere = notHere
        self.logo = logo
    }

    /// The titles of one kind; nil: of both, by turns, a series first
    /// and each kind in its own order (a chart ranks its series and its
    /// films apart: by turns neither kind is buried under the other,
    /// and the first of each leads). Where one kind runs out, the rest
    /// of the other follows.
    public func titles(of kind: Title.Kind?) -> [Title] {
        switch kind {
        case .series?: return series
        case .film?: return films
        case nil:
            var mixed: [Title] = []
            mixed.reserveCapacity(series.count + films.count)
            for place in 0..<max(series.count, films.count) {
                if place < series.count { mixed.append(series[place]) }
                if place < films.count { mixed.append(films[place]) }
            }
            return mixed
        }
    }
}
