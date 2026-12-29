import Foundation

/// The catalogue every page is handed: the one the server the app is
/// connected to keeps, and nobody else's. A title's own page and every
/// picture, which rows a page has and the titles of each, and what a
/// search finds are all asked of that server.
///
/// **A server that has no catalogue to ask** (`NoCatalogue`: its owner
/// gave it no key) names no rows and finds nothing: the rows of a page
/// and a search then say so (`NoCatalogue`, which a page words in one
/// sentence), and a title it says nothing of is drawn by the name and
/// the year the app was handed. What such a server holds in its own
/// folders it answers of as any other does. Before the app is told of a
/// server's catalogue (`look(at:)`), and on a server that has no such
/// ways, it is the same.
public final class CatalogueTogether: Catalogue, @unchecked Sendable {
    private let lock = NSLock()
    private var titles: (any TitleKeeping)?

    public init() {}

    /// The server's catalogue the pages are answered from, from now on;
    /// nil for a server that has no such ways.
    public func look(at titles: (any TitleKeeping)?) {
        lock.withLock { self.titles = titles }
    }

    /// The server's catalogue, where there is one: for whoever loads a
    /// picture.
    public var server: (any TitleKeeping)? { lock.withLock { titles } }

    public func shelves(of page: ShelfPage) async throws -> [ShelfQuery] {
        guard let server else { throw NoCatalogue() }
        return try await server.shelves(of: page)
    }

    public func search(_ query: String) async throws -> SearchResults {
        guard let server else { throw NoCatalogue() }
        return try await server.search(query)
    }

    /// A row the server named, by the server's word for it. A row nobody
    /// named has nothing: the app lists none of its own.
    public func titles(on shelf: ShelfQuery) async throws -> [Title] {
        guard let server, let named = shelf.named else { return [] }
        do {
            return try await server.titles(onShelf: named)
        } catch is NoCatalogue {
            // The catalogue went since the row was named: the row has
            // nothing, and the page that is made next says so.
            return []
        }
    }

    /// A title the server has no catalogue to say anything of is drawn by
    /// the name and the year the app was handed, with no words, no
    /// picture and no episodes: a film of it plays, and a series' page
    /// says why it lists none (`NextTogether`).
    public func detail(of title: Title) async throws -> TitleDetail {
        guard let server else { return TitleDetail(title: title) }
        do {
            return try await server.detail(of: title)
        } catch is NoCatalogue {
            return TitleDetail(title: Title(id: title.id, kind: title.kind, name: title.name, year: title.year))
        }
    }
}
