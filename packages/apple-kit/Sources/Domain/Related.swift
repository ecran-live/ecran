import Foundation

/// The titles a title's page leads to: the other
/// films of a film's collection (the Avengers' films on Endgame's
/// page), and titles like it. The catalogue has neither; the server
/// makes them.
public struct RelatedTitles: Equatable, Sendable {
    /// A film's collection: its name as its keeper has it ("The
    /// Avengers Collection") and its films in the order they came out,
    /// the film itself among them.
    public struct Collection: Equatable, Sendable {
        public let name: String
        public let films: [Title]

        public init(name: String, films: [Title]) {
            self.name = name
            self.films = films
        }
    }

    /// Nil: the title belongs to none (every series, most films).
    public let collection: Collection?
    /// Titles like it, the likeliest first, each of its own kind,
    /// without the collection's own.
    public let similar: [Title]
    /// Which of all of them have nothing to play yet, by their ids:
    /// the server looked and found no release of them, or the film
    /// is still to come out. One the server has not looked
    /// for is not among them.
    public let notHere: Set<String>

    public init(collection: Collection? = nil, similar: [Title] = [], notHere: Set<String> = []) {
        self.collection = collection
        self.similar = similar
        self.notHere = notHere
    }

    /// Every title named, each once.
    public var titles: [Title] {
        var seen = Set<String>()
        return ((collection?.films ?? []) + similar).filter { seen.insert($0.id).inserted }
    }
}
