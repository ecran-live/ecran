import Domain
import Foundation

/// One streaming service on the home page: a tile that opens the
/// service's own page. It is drawn from the service's
/// list: its wordmark where the server handed one on, its name in type
/// otherwise, and the first titles of the list for the large preview
/// while the focus is on the tile.
public struct ServiceTile: Identifiable, Equatable, Sendable {
    public let chart: Chart
    /// The service's own name, the same in every language.
    public let name: String
    public let logo: URL?
    /// What is trending there, its series and its films by turns: the
    /// first of them is the picture behind the preview, the first few
    /// are named in it. Never empty: a service with nothing has no tile.
    public let leads: [Title]

    /// How many of them the preview names.
    public static let named = 4

    public init(chart: Chart, name: String, logo: URL?, leads: [Title]) {
        self.chart = chart
        self.name = name
        self.logo = logo
        self.leads = leads
    }

    public var id: Chart { chart }

    /// The tile's card among the page's cards.
    public var card: BrowseCard { BrowseCard(row: .services, titleID: chart.rawValue) }

    /// "Trinity · From · The Bodyguard · Pride and Prejudice".
    public var leadNames: String {
        leads.prefix(Self.named).map(\.name).joined(separator: " · ")
    }
}
