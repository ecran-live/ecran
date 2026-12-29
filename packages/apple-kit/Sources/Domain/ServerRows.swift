import Foundation

/// A row of the home page that the server brings: its collection, or one
/// of a plugin's. It names titles; what they look like is the catalogue's
/// to say, so each comes with no more than a name and a year, or without.
public struct ServerRow: Equatable, Sendable {
    /// The server's own name for the row, the same from one answer to the next.
    public let id: String
    /// The row's name as the server words it.
    public let name: String
    public let titles: [Title]
    /// Which of them the server says have nothing to play.
    public let notHere: Set<String>
    /// It is the server's own collection, which the app has a name for.
    public let isTheCollection: Bool

    public init(id: String, name: String, titles: [Title], notHere: Set<String> = [], isTheCollection: Bool = false) {
        self.id = id
        self.name = name
        self.titles = titles
        self.notHere = notHere
        self.isTheCollection = isTheCollection
    }
}

/// Every row the server has now, in its order.
public struct ServerRows: Equatable, Sendable {
    public let rows: [ServerRow]
    /// Somebody the server asked did not answer: a row that is missing may
    /// be there at the next asking.
    public let isPartial: Bool

    public init(_ rows: [ServerRow], isPartial: Bool = false) {
        self.rows = rows
        self.isPartial = isPartial
    }
}
