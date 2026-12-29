import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// The kit's ways to a server whose owner gave it no key for its
/// catalogue, against a real one: what it says of the titles its own
/// folders hold, and that it says "no catalogue" of everything else,
/// which is what a page words in one sentence. No other catalogue is
/// asked in its place: the kit knows of none.
///
/// The stage's folder holds one film and the first two episodes of one
/// series, named by the ids in their files' names.
@Suite(.enabled(if: Stage.keyless != nil, "no stage without a catalogue: `pnpm --filter @ecran/mac e2e:kit` starts one, after the one that has a catalogue"),
       .serialized, .timeLimit(.minutes(1)))
struct KeylessStageTests {
    private static let film = Title(id: "tt0063350", kind: .film, name: "")
    private static let series = Title(id: "tt0046642", kind: .series, name: "")
    /// A series no file of the stage's folder is of.
    private static let elsewhere = Title(id: "tt0108778", kind: .series, name: "Friends")

    private static let http = URLSessionHTTPExchange(userAgent: "EcranKit-tests", followsRedirects: false)

    private static let joined = Task { () throws -> ServerLink in
        try await #require(Stage.keyless).join(http: http, as: "The kit's tests, with no catalogue")
    }

    private let ways = EcranWays(http: KeylessStageTests.http)

    @Test func theServerNamesNoRowsAndFindsNothingAndSaysThatItHasNoCatalogue() async throws {
        let titles = try #require(ways.titles(on: try await Self.joined.value, in: .english))
        for page in [ShelfPage.home, .series, .films, .anime] {
            await #expect(throws: NoCatalogue.self) { _ = try await titles.shelves(of: page) }
        }
        await #expect(throws: NoCatalogue.self) { _ = try await titles.search("holmes") }
        // The catalogue every page is handed says the same, and asks nobody else.
        let together = CatalogueTogether()
        together.look(at: titles)
        await #expect(throws: NoCatalogue.self) { _ = try await together.shelves(of: .series) }
        await #expect(throws: NoCatalogue.self) { _ = try await together.search("holmes") }
    }

    @Test func aTitleItsFoldersHoldIsItsNameItsYearAndTheEpisodesThereAreFilesOf() async throws {
        let titles = try #require(ways.titles(on: try await Self.joined.value, in: .english))
        let film = try await titles.detail(of: Self.film)
        #expect(film.title.name == "Night of the Living Dead" && film.title.year == "1968")
        // No words and no picture: nobody was asked for one.
        #expect(film.title.poster == nil && film.overview == nil)
        let series = try await titles.detail(of: Self.series)
        #expect(series.title.name == "Sherlock Holmes")
        #expect(series.episodes.map { [$0.season, $0.number] } == [[1, 1], [1, 2]])
        #expect(series.episodes.allSatisfy { $0.name == nil && $0.aired == nil && $0.still == nil })
        // Of a title no file is of it says nothing, and a page draws it by what the app was handed.
        await #expect(throws: NoCatalogue.self) { _ = try await titles.detail(of: Self.elsewhere) }
        let together = CatalogueTogether()
        together.look(at: titles)
        #expect(try await together.detail(of: Self.elsewhere) == TitleDetail(title: Self.elsewhere))
    }

    @Test func whatAPressDoesIsSaidOfWhatTheFoldersHoldAndOfNoSeriesTheyHoldNothingOf() async throws {
        let link = try await Self.joined.value
        let people = try #require(ways.people(on: link))
        let next = try #require(ways.next(on: link, in: .english))
        let id = "keyless-\(UUID().uuidString.prefix(8))"
        try await people.keep(Profile(id: id, name: "Ana \(id.suffix(4))", colour: 2))
        // Nothing was played: a series' button is its first episode there is a file of, and the second follows it.
        #expect(try await next.next(of: Self.series, after: nil, for: id) == NextPlay(why: .first, episode: (1, 1)))
        let first = Episode(seriesID: Self.series.id, season: 1, number: 1)
        #expect(try await next.next(of: Self.series, after: first, for: id) == NextPlay(why: .next, episode: (1, 2)))
        // Nothing follows the last there is a file of.
        #expect(try await next.next(of: Self.series, after: Episode(seriesID: Self.series.id, season: 1, number: 2), for: id) == nil)
        // The row and what was finished are answered, with nothing in them yet.
        #expect(try await next.continuing(of: id).isEmpty)
        #expect(try await next.watched(of: id).isEmpty)
        // A series the folders hold nothing of: the server guesses no order, and the page says the one sentence.
        await #expect(throws: NoCatalogue.self) { _ = try await next.next(of: Self.elsewhere, after: nil, for: id) }
    }
}
