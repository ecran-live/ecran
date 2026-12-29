import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// What a press does, as an Ecran server says it: what a profile has to
/// go on with, what a title's Play means, what follows an episode and
/// what was finished, each held to the contract's own example files,
/// asked with the device's credential, and a title somebody watches sent
/// in a body and in no address.
@Suite struct EcranNextTests {
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let server = "https://10.0.0.2:32726"
    private let film = Title(id: "tt0063350", kind: .film, name: "Night of the Living Dead")
    private let series = Title(id: "tt0046642", kind: .series, name: "Sherlock Holmes")

    private func next(_ http: StubHTTPExchange, in language: AppLanguage = .english) throws -> any NextKeeping {
        try #require(EcranWays(http: http).next(on: link.serverLink, in: language))
    }

    private func answered(_ line: String, _ body: Data, status: Int = 200) -> StubHTTPExchange {
        StubHTTPExchange([line: [.status(status, String(decoding: body, as: UTF8.self))]])
    }

    private func continuing(answered body: Data, in language: AppLanguage = .english) async throws -> [ContinuingLine] {
        try await next(answered("GET \(server)/v1/profiles/everyone/continuing?language=\(language.rawValue)", body), in: language)
            .continuing(of: "everyone")
    }

    private func play(of title: Title, after episode: Episode? = nil, answered body: Data) async throws -> NextPlay? {
        try await next(answered("POST \(server)/v1/profiles/everyone/next", body)).next(of: title, after: episode, for: "everyone")
    }

    private func watched(answered body: Data) async throws -> [Title] {
        try await next(answered("GET \(server)/v1/profiles/everyone/watched?language=en", body)).watched(of: "everyone")
    }

    // MARK: what there is to go on with

    @Test func theLinesAreReadInTheServersOrderWithItsPicturesAndWhyEachIsThere() async throws {
        let lines = try await continuing(answered: Examples.good("continuing", "a-film-and-two-episodes"))
        #expect(lines.map(\.title.id) == ["tt0063350", "tt0046642", "tt0000042"])
        #expect(lines.map(\.title.kind) == [.film, .series, .series])
        #expect(lines[0].title.name == "Night of the Living Dead" && lines[0].title.year == "1968" && lines[0].episode == nil)
        #expect(lines[0].why == .left(position: 3180, duration: 5760))
        #expect(lines[0].title.poster?.absoluteString == "\(server)/v1/pictures/tt0063350/poster")
        #expect(lines[0].title.backdrop?.absoluteString == "\(server)/v1/pictures/tt0063350/wide")
        // Only the pictures the line says there are.
        #expect(lines[0].title.logo == nil)
        #expect(lines[1].title.logo?.absoluteString == "\(server)/v1/pictures/tt0046642/logo?language=en")
        // An episode by its numbers, with its own picture where the line says it has one.
        #expect(lines[1].episode?.playable == .episode(seriesID: "tt0046642", season: 2, number: 3))
        #expect(lines[1].episode?.still?.absoluteString == "\(server)/v1/pictures/tt0046642/2/3")
        #expect(lines[1].why == .left(position: 780.5, duration: 1620))
        #expect(lines[2].why == .next && lines[2].episode?.still == nil)
    }

    @Test func aNewEpisodeIsSaidToBeNewAndALineTheCatalogueKnowsNothingOfHasNoName() async throws {
        let new = try await continuing(answered: Examples.good("continuing", "a-new-episode-first"))
        #expect(new.map(\.why) == [.new, .left(position: 3180, duration: 5760)])
        let bare = try await continuing(answered: Examples.good("continuing", "a-film-the-catalogue-knows-nothing-of"))
        #expect(bare.count == 1 && bare[0].title.name.isEmpty && bare[0].title.year == nil && bare[0].title.poster == nil)
        #expect(try await continuing(answered: Examples.good("continuing", "nothing-to-go-on-with")).isEmpty)
    }

    @Test func theNameIsAskedForInTheLanguageTheAppSpeaks() async throws {
        let lines = try await continuing(answered: Examples.good("continuing", "an-episode-left"), in: .romanian)
        #expect(lines[0].title.logo?.absoluteString == "\(server)/v1/pictures/tt0046642/logo?language=ro")
    }

    @Test func everyGoodExampleOfWhatThereIsToGoOnWithIsReadAndEveryBadOneIsNoAnswer() async throws {
        for example in try Examples.all("continuing", "good") { _ = try await continuing(answered: example.data) }
        let bad = try Examples.all("continuing", "bad")
        #expect(bad.count == 13)
        for example in bad {
            await #expect(throws: Failure.self, "\(example.name)") { try await continuing(answered: example.data) }
        }
        // A picture said twice is no list of the pictures there are, and
        // a place that is past its length is none.
        for line in [#"{"title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"pictures":["poster","poster"],"why":"left","position":60,"duration":90}"#,
                     #"{"title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"pictures":[],"why":"left","position":91,"duration":90}"#] {
            await #expect(throws: Failure.self) { try await continuing(answered: Data(#"{"lines":[\#(line)]}"#.utf8)) }
        }
    }

    // MARK: what plays next

    @Test func whatAFilmsPlayMeansIsReadWithItsWhy() async throws {
        #expect(try await play(of: film, answered: Examples.good("next", "a-film-left")) == NextPlay(why: .left(position: 3180, duration: 5760)))
        #expect(try await play(of: film, answered: Examples.good("next", "a-film-from-its-beginning")) == NextPlay(why: .first))
        #expect(try await play(of: film, answered: Examples.good("next", "a-film-again")) == NextPlay(why: .again))
    }

    @Test func whatASeriesPlayMeansNamesAnEpisodeByItsNumbers() async throws {
        #expect(try await play(of: series, answered: Examples.good("next", "an-episode-left"))
            == NextPlay(why: .left(position: 780.5, duration: 1620), episode: (2, 3)))
        #expect(try await play(of: series, answered: Examples.good("next", "the-next-episode")) == NextPlay(why: .next, episode: (1, 2)))
        #expect(try await play(of: series, answered: Examples.good("next", "the-first-episode")) == NextPlay(why: .first, episode: (1, 1)))
        #expect(try await play(of: series, answered: Examples.good("next", "the-first-episode-again")) == NextPlay(why: .again, episode: (1, 1)))
        #expect(try await play(of: series, answered: Examples.good("next", "a-special-left"))
            == NextPlay(why: .left(position: 60, duration: 1620), episode: (0, 1)))
        // An answer with no member at all: nothing plays.
        #expect(try await play(of: series, answered: Examples.good("next", "nothing-plays")) == nil)
        #expect(try await play(of: series, after: Episode(seriesID: series.id, season: 2, number: 9),
                               answered: Examples.good("next", "nothing-plays")) == nil)
    }

    @Test func everyGoodExampleOfWhatPlaysIsReadAndEveryBadOneIsNoAnswer() async throws {
        struct Named: Decodable { let season: Int? }
        for example in try Examples.all("next", "good") {
            // A film's answer names no episode, and a series' names one.
            let ofASeries = try JSONDecoder().decode(Named.self, from: example.data).season != nil
            _ = try await play(of: ofASeries ? series : film, answered: example.data)
        }
        let bad = try Examples.all("next", "bad")
        #expect(bad.count == 8)
        for example in bad {
            for title in [film, series] {
                await #expect(throws: Failure.self, "\(example.name)") { try await play(of: title, answered: example.data) }
            }
        }
    }

    @Test func anAnswerIsHeldToWhatWasAskedOf() async throws {
        // A film plays no episode, a series plays one, and nothing follows a film.
        await #expect(throws: Failure.self) { try await play(of: film, answered: Examples.good("next", "the-first-episode")) }
        await #expect(throws: Failure.self) { try await play(of: series, answered: Examples.good("next", "a-film-left")) }
        await #expect(throws: Failure.self) { try await play(of: film, answered: Data(#"{"why":"next"}"#.utf8)) }
    }

    @Test func theTitleGoesInABodyAsTheContractsAskAndInNoAddress() async throws {
        let http = answered("POST \(server)/v1/profiles/everyone/next", try Examples.good("next", "the-next-episode"))
        let keeping = try next(http, in: .romanian)
        _ = try await keeping.next(of: series, after: nil, for: "everyone")
        _ = try await keeping.next(of: series, after: Episode(seriesID: series.id, season: 1, number: 3), for: "everyone")
        _ = try? await keeping.next(of: film, after: nil, for: "everyone")
        #expect(http.sent.count == 3)
        for sent in http.sent {
            #expect(sent.url.absoluteString == "\(server)/v1/profiles/everyone/next" && sent.url.query == nil)
            #expect(sent.headers["Authorization"] == "Bearer \(PairingServer.credential)" && sent.headers["Content-Type"] == "application/json")
        }
        // Each body is the contract's `next-ask`, as its examples write it, in the app's language.
        func example(_ name: String) throws -> NSDictionary {
            let said = try #require(try JSONSerialization.jsonObject(with: Examples.good("next-ask", name)) as? [String: Any])
            return said.merging(["language": "ro"]) { _, new in new } as NSDictionary
        }
        #expect(http.sent[0].json as NSDictionary == (try example("in-a-language")))
        #expect(http.sent[1].json as NSDictionary == (try example("after-an-episode")))
        #expect(http.sent[2].json as NSDictionary == (try example("a-film")))
        // At home the server is held to its key for it as for anything.
        #expect(http.heldTo.count == 1)
    }

    @Test func whatTheContractHasNoAskForIsSentToNobody() async throws {
        let http = StubHTTPExchange()
        let keeping = try next(http)
        let one = Episode(seriesID: series.id, season: 1, number: 3)
        // Another id than IMDb's, an episode of a film, and numbers outside the contract's bounds.
        await #expect(throws: Failure.self) { try await keeping.next(of: Title(id: "603", kind: .film, name: "A film"), after: nil, for: "everyone") }
        await #expect(throws: Failure.self) { try await keeping.next(of: film, after: one, for: "everyone") }
        for (season, number) in [(1, 0), (-1, 1), (10000, 1), (1, 100_000)] {
            let episode = Episode(seriesID: series.id, season: season, number: number)
            await #expect(throws: Failure.self, "\(season) \(number)") { try await keeping.next(of: series, after: episode, for: "everyone") }
        }
        // And a profile's id that is none is in no address.
        for profile in ["", "every/one", "everyone?language=en", "../device", String(repeating: "a", count: 37)] {
            await #expect(throws: Failure.self, "\(profile)") { try await keeping.continuing(of: profile) }
            await #expect(throws: Failure.self, "\(profile)") { try await keeping.next(of: series, after: nil, for: profile) }
            await #expect(throws: Failure.self, "\(profile)") { try await keeping.watched(of: profile) }
        }
        #expect(http.sent.isEmpty)
        // The contract's own good asks are ones this device would make.
        #expect(NextAskWire(series, after: Episode(seriesID: series.id, season: 0, number: 1), language: .english) != nil)
    }

    // MARK: what was finished

    @Test func whatWasFinishedIsReadInTheServersOrderEachKindAsItIsSaid() async throws {
        let titles = try await watched(answered: Examples.good("watched", "films-and-a-series"))
        #expect(titles.map(\.id) == ["tt0063350", "tt0046642", "tt0017136"] && titles.map(\.kind) == [.film, .series, .film])
        #expect(titles[0].name == "Night of the Living Dead" && titles[0].year == "1968")
        #expect(titles[0].poster?.absoluteString == "\(server)/v1/pictures/tt0063350/poster" && titles[0].logo == nil)
        #expect(titles[1].logo?.absoluteString == "\(server)/v1/pictures/tt0046642/logo?language=en")
        #expect(titles[2].poster != nil && titles[2].backdrop == nil)
        let bare = try await watched(answered: Examples.good("watched", "a-film-the-catalogue-knows-nothing-of"))
        #expect(bare.count == 1 && bare[0].name.isEmpty && bare[0].poster == nil)
        // A title said twice is there once.
        let twice = Data(#"{"titles":[{"kind":"movie","ids":{"imdb":"tt0063350"},"pictures":[]},{"kind":"movie","ids":{"imdb":"tt0063350"},"pictures":[]}]}"#.utf8)
        #expect(try await watched(answered: twice).count == 1)
    }

    @Test func everyGoodExampleOfWhatWasFinishedIsReadAndEveryBadOneIsNoAnswer() async throws {
        for example in try Examples.all("watched", "good") { _ = try await watched(answered: example.data) }
        let bad = try Examples.all("watched", "bad")
        #expect(bad.count == 8)
        for example in bad {
            await #expect(throws: Failure.self, "\(example.name)") { try await watched(answered: example.data) }
        }
    }

    // MARK: what a server says in place of an answer

    @Test func aServerWithNoCatalogueSaysSoToAllThreeInItsOwnWord() async throws {
        let none = try Examples.good("failure", "no-catalogue")
        let http = StubHTTPExchange([
            "GET \(server)/v1/profiles/everyone/continuing?language=en": [.status(404, String(decoding: none, as: UTF8.self))],
            "POST \(server)/v1/profiles/everyone/next": [.status(404, String(decoding: none, as: UTF8.self))],
            "GET \(server)/v1/profiles/everyone/watched?language=en": [.status(404, String(decoding: none, as: UTF8.self))],
        ])
        let keeping = try next(http)
        await #expect(throws: NoCatalogue.self) { try await keeping.continuing(of: "everyone") }
        await #expect(throws: NoCatalogue.self) { try await keeping.next(of: film, after: nil, for: "everyone") }
        await #expect(throws: NoCatalogue.self) { try await keeping.watched(of: "everyone") }
    }

    @Test func aProfileThatIsNoneAndAGuestWhoAskedTooMuchAreEachSaidAsTheyAre() async throws {
        let gone = Data(#"{"error":{"word":"not-found"}}"#.utf8), busy = Data(#"{"error":{"word":"busy"}}"#.utf8)
        await #expect(throws: StandingRefusal.noSuchProfile) {
            try await next(answered("GET \(server)/v1/profiles/everyone/continuing?language=en", gone, status: 404)).continuing(of: "everyone")
        }
        await #expect(throws: StandingRefusal.noSuchProfile) {
            try await next(answered("GET \(server)/v1/profiles/everyone/watched?language=en", gone, status: 404)).watched(of: "everyone")
        }
        await #expect(throws: StandingRefusal.busy) {
            try await next(answered("GET \(server)/v1/profiles/everyone/continuing?language=en", busy, status: 429)).continuing(of: "everyone")
        }
        await #expect(throws: StandingRefusal.busy) {
            try await next(answered("POST \(server)/v1/profiles/everyone/next", busy, status: 429)).next(of: series, after: nil, for: "everyone")
        }
        // Of a title, "not-found" is as well a series the catalogue knows
        // nothing of: who watches is not asked again for it.
        await #expect(throws: Failure.self) {
            try await next(answered("POST \(server)/v1/profiles/everyone/next", gone, status: 404)).next(of: series, after: nil, for: "everyone")
        }
        // Anything else is a failure for a page, and a server that cannot be asked is one.
        await #expect(throws: Failure.self) {
            try await next(answered("GET \(server)/v1/profiles/everyone/continuing?language=en", Data(#"{"error":{"word":"unavailable"}}"#.utf8), status: 503))
                .continuing(of: "everyone")
        }
        await #expect(throws: Failure.self) { try await next(StubHTTPExchange()).watched(of: "everyone") }
    }

    @Test func aLinkWithNoCredentialHasNoSuchWays() {
        let unpaired = EcranLink(address: link.address, name: link.name, key: link.key, credential: nil)
        #expect(EcranWays(http: StubHTTPExchange()).next(on: unpaired.serverLink, in: .english) == nil)
    }
}
