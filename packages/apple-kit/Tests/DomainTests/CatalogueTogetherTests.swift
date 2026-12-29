import Domain
import Foundation
import Testing

/// The catalogue the pages are handed: the server's own for everything,
/// and nobody else's. A server with no catalogue names no rows and finds
/// nothing, which is said as that; a title it says nothing of is its name
/// and its year.
@Suite struct CatalogueTogetherTests {
    private static let film = Title(id: "tt0063350", kind: .film, name: "Night of the Living Dead", year: "1968",
                                    poster: URL(string: "https://pictures.example.com/poster/tt0063350"), overview: "As a row said it.", rating: "7.8")
    private static let series = Title(id: "tt0046642", kind: .series, name: "Sherlock Holmes", year: "1954–1955",
                                      poster: URL(string: "https://pictures.example.com/poster/tt0046642"))
    private static let named = ShelfQuery(named: "movies-trending", kind: .film, order: .trending)

    /// A server's catalogue: one that answers, or one that has none.
    private struct Servers: TitleKeeping {
        var none = false
        private func its(_ id: String, _ name: String) -> Title {
            Title(id: id, kind: .film, name: name, poster: picture(.poster, of: id), rating: "7.6")
        }

        func detail(of title: Title) async throws -> TitleDetail {
            if none { throw NoCatalogue() }
            return TitleDetail(title: Title(id: title.id, kind: title.kind, name: "As the server says it"), overview: "The server's words.")
        }

        func shelves(of page: ShelfPage) async throws -> [ShelfQuery] {
            if none { throw NoCatalogue() }
            return page == .home ? [named] : []
        }

        func titles(onShelf id: String) async throws -> [Title] {
            if none { throw NoCatalogue() }
            return [its("tt0017136", "On the shelf \(id)")]
        }

        func search(_ words: String) async throws -> SearchResults {
            if none { throw NoCatalogue() }
            return SearchResults(series: [], films: [its("tt0013442", "Found for \(words)")])
        }

        func picture(_ which: TitlePicture, of id: String) -> URL? { URL(string: "https://server.example.com/v1/pictures/\(id)/\(which.rawValue)") }
        func isOwn(_ address: URL) -> Bool { address.host == "server.example.com" }
        func bytes(at address: URL) async -> Data? { nil }
    }

    @Test func beforeTheAppIsToldOfAServersCatalogueThereIsNoneToAsk() async throws {
        let together = CatalogueTogether()
        #expect(together.server == nil)
        await #expect(throws: NoCatalogue.self) { try await together.shelves(of: .home) }
        await #expect(throws: NoCatalogue.self) { try await together.search("metropolis") }
        #expect(try await together.titles(on: Self.named).isEmpty)
        // A title is what the app was handed, and nothing more.
        #expect(try await together.detail(of: Self.film) == TitleDetail(title: Self.film))
    }

    @Test func everythingIsTheServers() async throws {
        let together = CatalogueTogether()
        together.look(at: Servers())
        #expect(try await together.detail(of: Self.film).overview == "The server's words.")
        #expect(try await together.shelves(of: .home) == [Self.named])
        // A row is asked for by the server's word for it, and its titles
        // say the rating the server's catalogue has.
        let listed = try await together.titles(on: Self.named)
        #expect(listed.map(\.name) == ["On the shelf movies-trending"] && listed[0].rating == "7.6")
        #expect(listed[0].poster?.host == "server.example.com")
        let found = try await together.search("metropolis")
        #expect(found.series.isEmpty && found.films.map(\.name) == ["Found for metropolis"])
        // And nothing, once the app is connected to a server without such ways.
        together.look(at: nil)
        await #expect(throws: NoCatalogue.self) { try await together.search("metropolis") }
    }

    @Test func aServerWithNoCatalogueNamesNoRowsAndFindsNothingAndSaysSo() async throws {
        let together = CatalogueTogether()
        together.look(at: Servers(none: true))
        // Nobody else is asked in its place: the page words the one sentence.
        await #expect(throws: NoCatalogue.self) { try await together.shelves(of: .series) }
        await #expect(throws: NoCatalogue.self) { try await together.search("holmes") }
        // A row the server named while it had a catalogue has nothing once it has none.
        #expect(try await together.titles(on: Self.named).isEmpty)
        // A row nobody named is nobody's to answer: the app lists none of its own.
        #expect(try await together.titles(on: ShelfQuery(chart: .netflix, kind: .film)).isEmpty)
    }

    @Test func onAServerWithNoCatalogueATitleItSaysNothingOfIsItsNameAndItsYear() async throws {
        let together = CatalogueTogether()
        together.look(at: Servers(none: true))
        // No words, no picture, no rating: what a row said of it is not the catalogue's.
        let film = try await together.detail(of: Self.film)
        #expect(film == TitleDetail(title: Title(id: "tt0063350", kind: .film, name: "Night of the Living Dead", year: "1968")))
        // A series lists no episode: nobody is asked for an order of them.
        let series = try await together.detail(of: Self.series)
        #expect(series.title == Title(id: "tt0046642", kind: .series, name: "Sherlock Holmes", year: "1954–1955") && series.episodes.isEmpty)
    }
}
