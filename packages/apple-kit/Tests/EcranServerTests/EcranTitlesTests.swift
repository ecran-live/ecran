import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// What an Ecran server's catalogue says of a title, held to the
/// contract's own example files; and its pictures, which are asked of the
/// server with the device's credential and of nobody else.
@Suite struct EcranTitlesTests {
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let server = "https://10.0.0.2:32726"
    private let film = Title(id: "tt0063350", kind: .film, name: "Night of the Living Dead", year: "1968")

    private func titles(_ http: StubHTTPExchange, in language: AppLanguage = .english) throws -> any TitleKeeping {
        try #require(EcranWays(http: http).titles(on: link.serverLink, in: language))
    }

    private func detail(of title: Title, answered body: Data, in language: AppLanguage = .english) async throws -> TitleDetail {
        let kind = title.kind == .film ? "movie" : "series"
        let at = "GET \(server)/v1/titles/\(title.id)?kind=\(kind)&language=\(language.rawValue)"
        return try await titles(StubHTTPExchange([at: [.status(200, String(decoding: body, as: UTF8.self))]]), in: language).detail(of: title)
    }

    @Test func aFilmIsReadInTheAppsWords() async throws {
        let read = try await detail(of: film, answered: Examples.good("title", "a-film"))
        #expect(read.title.name == "Night of the Living Dead")
        #expect(read.title.year == "1968")
        #expect(read.runtime == "96 min")
        #expect(read.rating == "7.6")
        #expect(read.genres == ["Horror", "Thriller"])
        #expect(read.directors == ["George A. Romero"])
        #expect(read.country == "United States of America")
        #expect(read.released == Date(timeIntervalSince1970: -39_225_600))
        // Its pictures are addresses of the server's own, and of nobody else.
        #expect(read.title.poster?.absoluteString == "\(server)/v1/pictures/tt0063350/poster")
        #expect(read.backdrop?.absoluteString == "\(server)/v1/pictures/tt0063350/wide")
        #expect(read.title.logo?.absoluteString == "\(server)/v1/pictures/tt0063350/logo?language=en")
        #expect(read.episodes.isEmpty)
    }

    @Test func aSeriesHasItsEpisodesAndTheYearsItRan() async throws {
        let series = Title(id: "tt0046642", kind: .series, name: "")
        let read = try await detail(of: series, answered: Examples.good("title", "a-series-with-its-episodes"), in: .romanian)
        #expect(read.title.year == "1954–1955")
        #expect(read.title.backdrop == nil)
        #expect(read.seasons.map(\.number) == [1, 0])
        let first = try #require(read.seasons.first?.episodes.first)
        #expect(first.name == "The Case of the Cunningham Heritage")
        #expect(first.still?.absoluteString == "\(server)/v1/pictures/tt0046642/1/1")
        #expect(read.seasons.first?.episodes.last?.still == nil)
        // A series that goes on says so by its year.
        let going = try await detail(of: Title(id: "tt0052520", kind: .series, name: ""), answered: Examples.good("title", "a-series-with-everything-said"))
        #expect(going.title.year == "1959–")
    }

    @Test func everyGoodExampleIsReadAndEveryBadOneIsNoAnswer() async throws {
        struct Named: Decodable {
            struct IDs: Decodable { let imdb: String }
            let kind: String
            let ids: IDs
        }
        for example in try Examples.all("title", "good") {
            let named = try JSONDecoder().decode(Named.self, from: example.data)
            _ = try await detail(of: Title(id: named.ids.imdb, kind: named.kind == "movie" ? .film : .series, name: ""), answered: example.data)
        }
        for example in try Examples.all("title", "bad") {
            await #expect(throws: Failure.self, "\(example.name)") { try await detail(of: film, answered: example.data) }
        }
        // An answer about another title than the one asked of is none.
        await #expect(throws: Failure.self) {
            try await detail(of: Title(id: "tt0013442", kind: .film, name: ""), answered: Examples.good("title", "a-film"))
        }
        await #expect(throws: Failure.self) {
            try await detail(of: Title(id: "tt0063350", kind: .series, name: ""), answered: Examples.good("title", "a-film"))
        }
    }

    @Test func aServerWithoutACatalogueSaysSoAndNothingElseDoes() async throws {
        let at = "GET \(server)/v1/titles/tt0063350?kind=movie&language=en"
        let none = StubHTTPExchange([at: [.status(404, String(decoding: try Examples.good("failure", "no-catalogue"), as: UTF8.self))]])
        await #expect(throws: NoCatalogue.self) { try await titles(none).detail(of: film) }
        for failure in ["not-found", "unavailable"] {
            let http = StubHTTPExchange([at: [.status(failure == "not-found" ? 404 : 503, String(decoding: try Examples.good("failure", failure), as: UTF8.self))]])
            await #expect(throws: Failure.self, "\(failure)") { try await titles(http).detail(of: film) }
        }
    }

    @Test func anIdThatIsNoneOfTheCataloguesIsAskedOfNobody() async throws {
        let http = StubHTTPExchange()
        let keeping = try titles(http)
        for id in ["", "550", "tt12", "tt0063350/../../v1/device", "tt0063350?kind=movie"] {
            await #expect(throws: Failure.self, "\(id)") { try await keeping.detail(of: Title(id: id, kind: .film, name: "")) }
            #expect(keeping.picture(.poster, of: id) == nil, "\(id)")
        }
        #expect(http.sent.isEmpty)
    }

    @Test func aPictureIsAskedOfTheServerWithTheCredentialAndOfNobodyElse() async throws {
        let poster = "\(server)/v1/pictures/tt0063350/poster"
        let http = StubHTTPExchange([
            "GET \(poster)": [.status(200, "the bytes of a picture", headers: ["Content-Type": "image/jpeg"])],
            "GET \(server)/v1/pictures/tt0063350/wide": [.status(200, "<html>", headers: ["Content-Type": "text/html"])],
            "GET \(server)/v1/pictures/tt0063350/logo?language=en": [.status(404, #"{"error":{"word":"not-found"}}"#)],
        ])
        let keeping = try titles(http)
        #expect(await keeping.bytes(at: try #require(keeping.picture(.poster, of: "tt0063350"))) == Data("the bytes of a picture".utf8))
        // What the server does not call a picture is none, and so is one it has not.
        #expect(await keeping.bytes(at: try #require(keeping.picture(.wide, of: "tt0063350"))) == nil)
        #expect(await keeping.bytes(at: try #require(keeping.picture(.logo, of: "tt0063350"))) == nil)
        #expect(http.sent.count == 3)
        #expect(http.sent.allSatisfy { $0.headers["Authorization"] == "Bearer \(PairingServer.credential)" })
        // At home the server is held to its key for a picture as for anything.
        #expect(http.heldTo.count == 1)
        // An address that is not the server's own pictures is not asked with
        // the credential, by this way at all.
        for other in ["https://images.example.com/v1/pictures/tt0063350/poster", "\(server)/v1/device", "https://10.0.0.2:9/v1/pictures/tt0063350/poster",
                      "http://10.0.0.2:32726/v1/pictures/tt0063350/poster"] {
            let address = try #require(URL(string: other))
            #expect(!keeping.isOwn(address), "\(other)")
            #expect(await keeping.bytes(at: address) == nil, "\(other)")
        }
        #expect(http.sent.count == 3)
    }
}
