import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// Which rows a page has, a row's titles and what a search finds, as an
/// Ecran server's catalogue says them: each held to the contract's own
/// example files, asked of the server with the device's credential, and
/// what was typed sent in a body and in no address.
@Suite struct EcranShelvesTests {
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let server = "https://10.0.0.2:32726"

    private func titles(_ http: StubHTTPExchange, in language: AppLanguage = .english) throws -> any TitleKeeping {
        try #require(EcranWays(http: http).titles(on: link.serverLink, in: language))
    }

    private func answered(_ line: String, _ body: Data, status: Int = 200) -> StubHTTPExchange {
        StubHTTPExchange([line: [.status(status, String(decoding: body, as: UTF8.self))]])
    }

    private func shelves(of page: ShelfPage = .home, word: String = "home", answered body: Data) async throws -> [ShelfQuery] {
        try await titles(answered("GET \(server)/v1/shelves?page=\(word)", body)).shelves(of: page)
    }

    private func shelf(_ id: String, answered body: Data, in language: AppLanguage = .english) async throws -> [Title] {
        try await titles(answered("GET \(server)/v1/shelves/\(id)?language=\(language.rawValue)", body), in: language).titles(onShelf: id)
    }

    private func search(_ words: String, answered body: Data) async throws -> SearchResults {
        try await titles(answered("POST \(server)/v1/search", body)).search(words)
    }

    // MARK: a page's shelves

    @Test func aPagesShelvesAreRowsThatSayWhatTheyAreAndCarryTheServersWord() async throws {
        let home = try await shelves(answered: Examples.good("shelves", "the-home-page"))
        #expect(home == [ShelfQuery(named: "series-trending", kind: .series, order: .trending),
                         ShelfQuery(named: "movies-trending", kind: .film, order: .trending)])
        let films = try await shelves(of: .films, word: "movies", answered: Examples.good("shelves", "a-page-of-one-kind"))
        #expect(films == [ShelfQuery(named: "movies-popular", kind: .film, order: .popular),
                          ShelfQuery(named: "movies-new", kind: .film, order: .new(year: 2031)),
                          ShelfQuery(named: "movies-top-rated", kind: .film, order: .topRated),
                          ShelfQuery(named: "movies-genre-science-fiction", kind: .film, order: .popular, genre: "Sci-Fi")])
        let anime = try await shelves(of: .anime, word: "anime", answered: Examples.good("shelves", "the-anime-page"))
        #expect(anime == [ShelfQuery(named: "anime-series-popular", kind: .series, order: .popular, anime: true),
                          ShelfQuery(named: "anime-series-genre-comedy", kind: .series, order: .popular, genre: "Comedy", anime: true)])
        #expect(try await shelves(of: .series, word: "series", answered: Examples.good("shelves", "no-shelves")).isEmpty)
    }

    @Test func everyGenreTheContractSaysHasAName() {
        let said = ["action", "adventure", "animation", "comedy", "crime", "documentary", "drama", "family", "horror", "mystery", "romance",
                    "science-fiction", "thriller", "action-adventure", "scifi-fantasy"]
        #expect(Set(ShelvesWire.Named.genres.keys) == Set(said))
    }

    @Test func aShelfWhoseOrderOrGenreTheAppHasNoWordsForIsLeftOutAndTheOthersStay() async throws {
        let said = Data(#"""
        { "shelves": [
            { "id": "movies-popular", "kind": "movie", "order": "popular" },
            { "id": "movies-awarded", "kind": "movie", "order": "awarded" },
            { "id": "movies-genre-western", "kind": "movie", "order": "popular", "genre": "western" },
            { "id": "movies-new", "kind": "movie", "order": "new" },
            { "id": "movies-popular", "kind": "movie", "order": "top-rated" },
            { "id": "series-genre-scifi-fantasy", "kind": "series", "order": "popular", "genre": "scifi-fantasy" }
        ] }
        """#.utf8)
        // What is new of no year says nothing; a shelf said twice is a row once.
        #expect(try await shelves(answered: said) == [
            ShelfQuery(named: "movies-popular", kind: .film, order: .popular),
            ShelfQuery(named: "series-genre-scifi-fantasy", kind: .series, order: .popular, genre: "Sci-Fi & Fantasy"),
        ])
    }

    @Test func everyGoodExampleOfAPagesShelvesIsReadAndEveryBadOneIsNoAnswer() async throws {
        for example in try Examples.all("shelves", "good") { _ = try await shelves(answered: example.data) }
        for example in try Examples.all("shelves", "bad") {
            await #expect(throws: Failure.self, "\(example.name)") { try await shelves(answered: example.data) }
        }
    }

    // MARK: a shelf's titles

    @Test func aShelfsTitlesAreReadInTheAppsWordsWithTheServersPictures() async throws {
        let read = try await shelf("movies-popular", answered: Examples.good("shelf", "a-shelf"))
        #expect(read.map(\.id) == ["tt0063350", "tt0017136"] && read.allSatisfy { $0.kind == .film })
        #expect(read[0].name == "Night of the Living Dead" && read[0].year == "1968" && read[0].rating == "7.6")
        #expect(read[0].overview == "Seven people shut themselves in a farmhouse.")
        #expect(read[0].poster?.absoluteString == "\(server)/v1/pictures/tt0063350/poster")
        #expect(read[0].backdrop?.absoluteString == "\(server)/v1/pictures/tt0063350/wide")
        // Only the pictures the shelf says there are; and no rating where too few voted.
        #expect(read[1].poster == nil && read[1].backdrop == nil && read[1].rating == nil && read[1].year == nil)
        // Whether a title has its name as artwork the shelf does not say: it is asked for.
        #expect(read[1].logo?.absoluteString == "\(server)/v1/pictures/tt0017136/logo?language=en")
        let series = try await shelf("series-popular", answered: Examples.good("shelf", "words-in-another-language"), in: .romanian)
        #expect(series.map(\.kind) == [.series] && series[0].overview?.hasPrefix("Un detectiv") == true)
    }

    @Test func everyGoodExampleOfAShelfIsReadAndEveryBadOneIsNoAnswer() async throws {
        struct Named: Decodable { let id: String }
        for example in try Examples.all("shelf", "good") {
            _ = try await shelf(try JSONDecoder().decode(Named.self, from: example.data).id, answered: example.data)
        }
        for example in try Examples.all("shelf", "bad") {
            let id = (try? JSONDecoder().decode(Named.self, from: example.data).id) ?? "movies-popular"
            await #expect(throws: Failure.self, "\(example.name)") { try await shelf(id, answered: example.data) }
        }
        // An answer about another shelf than the one asked of is none.
        await #expect(throws: Failure.self) { try await shelf("movies-new", answered: Examples.good("shelf", "a-shelf")) }
        // A picture said twice is no list of the pictures there are.
        let twice = Data(#"{"id":"movies-popular","titles":[{"kind":"movie","ids":{"imdb":"tt0063350"},"name":"A film","pictures":["poster","poster"]}]}"#.utf8)
        await #expect(throws: Failure.self) { try await shelf("movies-popular", answered: twice) }
    }

    @Test func aWordThatIsNoShelfsIsAskedOfNobody() async throws {
        let http = StubHTTPExchange()
        let keeping = try titles(http)
        for id in ["", "m", "Movies-popular", "movies/popular", "movies-popular/../../device", "movies-popular?language=en", "9-movies",
                   String(repeating: "a", count: 65)] {
            await #expect(throws: Failure.self, "\(id)") { try await keeping.titles(onShelf: id) }
        }
        #expect(http.sent.isEmpty)
    }

    // MARK: a search

    @Test func aSearchSendsWhatWasTypedInABodyAndInNoAddress() async throws {
        let http = answered("POST \(server)/v1/search", try Examples.good("search", "series-and-films"))
        let found = try await titles(http, in: .romanian).search("noaptea morților vii")
        #expect(found.series.map(\.id) == ["tt0046642"] && found.series[0].kind == .series)
        #expect(found.films.map(\.id) == ["tt0063350", "tt0017136"] && found.films[0].rating == "7.6")
        #expect(found.films[0].poster?.absoluteString == "\(server)/v1/pictures/tt0063350/poster" && found.films[1].poster == nil)
        let sent = try #require(http.sent.first)
        #expect(http.sent.count == 1 && sent.url.absoluteString == "\(server)/v1/search" && sent.url.query == nil)
        #expect(sent.headers["Authorization"] == "Bearer \(PairingServer.credential)" && sent.headers["Content-Type"] == "application/json")
        // The body is the contract's `search-ask`, as its example writes it.
        let example = try JSONSerialization.jsonObject(with: Examples.good("search-ask", "in-a-language")) as? [String: String]
        #expect(sent.json as? [String: String] == example)
        // At home the server is held to its key for a search as for anything.
        #expect(http.heldTo.count == 1)
    }

    @Test func everyGoodExampleOfASearchIsReadAndEveryBadOneIsNoAnswer() async throws {
        for example in try Examples.all("search", "good") { _ = try await search("holmes", answered: example.data) }
        for example in try Examples.all("search", "bad") {
            await #expect(throws: Failure.self, "\(example.name)") { try await search("holmes", answered: example.data) }
        }
    }

    @Test func whatTheServerWouldRefuseAsTypedFindsNothingAndIsSentToNobody() async throws {
        struct Ask: Decodable { let words: String }
        let http = StubHTTPExchange()
        let keeping = try titles(http)
        // The contract's own bad asks that say words (one says none, and
        // one is bad for its language, which an app does not type).
        var refused = try Examples.all("search-ask", "bad").filter { $0.name != "a-language-of-five-letters" }
            .compactMap { try? JSONDecoder().decode(Ask.self, from: $0.data).words }
        #expect(refused.count == 3)
        refused += ["", "a", String(repeating: "a", count: 101), "living\ndead", "living\u{2028}dead"]
        for words in refused {
            #expect(try await keeping.search(words) == SearchResults(series: [], films: []), "\(words.count) characters")
        }
        #expect(http.sent.isEmpty)
        // And its good ones are words as they are.
        for example in try Examples.all("search-ask", "good") {
            let words = try JSONDecoder().decode(Ask.self, from: example.data).words
            #expect(SearchAskWire.words(words) == words, "\(example.name)")
        }
        #expect(SearchAskWire.words(String(repeating: "ș", count: 100)) != nil)
    }

    // MARK: a server without a catalogue

    @Test func aServerWithoutACatalogueSaysSoOfItsShelvesAndItsSearchAndNothingElseDoes() async throws {
        let none = String(decoding: try Examples.good("failure", "no-catalogue"), as: UTF8.self)
        let lines = ["GET \(server)/v1/shelves?page=home", "GET \(server)/v1/shelves/movies-popular?language=en", "POST \(server)/v1/search"]
        let without = try titles(StubHTTPExchange(Dictionary(uniqueKeysWithValues: lines.map { ($0, [.status(404, none)]) })))
        await #expect(throws: NoCatalogue.self) { try await without.shelves(of: .home) }
        await #expect(throws: NoCatalogue.self) { try await without.titles(onShelf: "movies-popular") }
        await #expect(throws: NoCatalogue.self) { try await without.search("holmes") }
        // A shelf the server does not have, and a source that is silent, are failures a page words.
        for failure in ["not-found", "unavailable"] {
            let body = String(decoding: try Examples.good("failure", failure), as: UTF8.self)
            let status = failure == "not-found" ? 404 : 503
            let with = try titles(StubHTTPExchange(Dictionary(uniqueKeysWithValues: lines.map { ($0, [.status(status, body)]) })))
            await #expect(throws: Failure.self, "\(failure)") { try await with.shelves(of: .home) }
            await #expect(throws: Failure.self, "\(failure)") { try await with.titles(onShelf: "movies-popular") }
            await #expect(throws: Failure.self, "\(failure)") { try await with.search("holmes") }
        }
    }
}
