import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// Where a profile's films and episodes stand on an Ecran server, held to
/// the contract's own example files: what the server's tests are held to
/// as well.
@Suite struct EcranStandingsTests {
    private static let now = Date(timeIntervalSince1970: 1_897_000_000)
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let places = "https://10.0.0.2:32726/v1/profiles/everyone/places"
    private let film = Playable.film(titleID: "tt0063350")
    private let episode = Playable.episode(seriesID: "tt0108778", season: 2, number: 5)

    private func ago(_ seconds: Double) -> Date { Self.now.addingTimeInterval(-seconds) }

    /// The ways' own, told the time: a test's clock stands.
    private func keeping(_ http: StubHTTPExchange) throws -> EcranStandings {
        var standings = try #require(EcranWays(http: http).standings(on: link.serverLink) as? EcranStandings)
        standings.now = { Self.now }
        return standings
    }

    private func changed(_ body: Data, since mark: String? = nil) async throws -> StandingsChanged {
        let at = "GET \(places)" + (mark.map { "?since=\($0)" } ?? "")
        return try await keeping(StubHTTPExchange([at: [.status(200, String(decoding: body, as: UTF8.self))]])).changed(since: mark, of: "everyone")
    }

    @Test func everyGoodExampleOfThePlacesIsRead() async throws {
        #expect(try await changed(Examples.good("places", "what-changed")) == StandingsChanged(standings: [
            Standing(playable: film, state: .left(position: 2710.5, duration: 5760), at: ago(40)),
            Standing(playable: episode, state: .watched(duration: 1320), at: ago(12)),
        ], mark: "3f9a1c0b7d2e4f60-42", whole: false))
        #expect(try await changed(Examples.good("places", "all-of-them")) == StandingsChanged(standings: [
            Standing(playable: film, state: .forgotten, at: ago(600)),
            Standing(playable: episode, state: .left(position: 700, duration: 1320), at: ago(12)),
        ], mark: "3f9a1c0b7d2e4f60-7", whole: true))
        #expect(try await changed(Examples.good("places", "nothing-kept-yet")) == StandingsChanged(standings: [], mark: "0", whole: true))
        #expect(try await changed(Examples.good("places", "nothing-changed")) == StandingsChanged(standings: [], mark: "3f9a1c0b7d2e4f60-42", whole: false))
        for example in try Examples.all("places", "good") {
            _ = try await changed(example.data)
        }
    }

    @Test func everyBadExampleIsNoAnswer() async throws {
        for example in try Examples.all("places", "bad") {
            await #expect(throws: Failure.self, "\(example.name)") { try await changed(example.data) }
        }
        // And an answer with a place that is none is no answer, though
        // the others in it are good.
        let good = try Examples.good("place", "a-film-left")
        for example in try Examples.all("place", "bad") {
            let body = Data(#"{"mark":"0","places":["#.utf8) + good + Data(",".utf8) + example.data + Data("]}".utf8)
            await #expect(throws: Failure.self, "\(example.name)") { try await changed(body) }
        }
        // A place that stands outside its length is none, which the
        // contract says in words.
        let outside = #"{"mark":"0","places":[{"title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"left","position":5761,"duration":5760,"ago":1}]}"#
        await #expect(throws: Failure.self) { try await changed(Data(outside.utf8)) }
    }

    @Test func aPlaceIsSaidAsTheContractsExamplesSayIt() async throws {
        for example in try Examples.all("place", "good") {
            let wanted = try #require(try JSONSerialization.jsonObject(with: example.data) as? NSDictionary)
            // A place that plays here is a device's to say, and is in no
            // answer: it is read as a place alone.
            let standing: Standing
            if wanted["here"] != nil {
                standing = try #require(try JSONDecoder().decode(PlaceWire.self, from: example.data).standing(now: Self.now))
                #expect(standing.here, "\(example.name)")
            } else {
                let read = try await changed(Data(#"{"mark":"0","places":["#.utf8) + example.data + Data("]}".utf8))
                standing = try #require(read.standings.first)
                #expect(!standing.here, "\(example.name)")
            }
            let http = StubHTTPExchange(["POST \(places)": [.status(204)]])
            try await keeping(http).tell([standing], of: "everyone")
            let sent = try #require(http.sent.first)
            #expect(sent.line == "POST \(places)" && sent.headers["Content-Type"] == "application/json", "\(example.name)")
            #expect(sent.headers["Authorization"] == "Bearer \(PairingServer.credential)")
            #expect((sent.json["places"] as? [NSDictionary]) == [wanted], "\(example.name)")
        }
    }

    /// A server is told how long ago, by this device's clock, in whole
    /// seconds and never of the future: no moment of a clock is sent.
    @Test func aServerIsToldHowLongAgoAndNeverAMoment() async throws {
        let http = StubHTTPExchange(["POST \(places)": [.status(204)]])
        try await keeping(http).tell([
            Standing(playable: film, state: .left(position: 100, duration: 6000), at: ago(90.4)),
            Standing(playable: episode, state: .watched(duration: nil), at: Self.now.addingTimeInterval(3600)),
            Standing(playable: .film(titleID: "tt0025316"), state: .forgotten, at: ago(20 * 365 * 86400)),
        ], of: "everyone")
        let said = try #require(http.sent.first?.json["places"] as? [[String: Any]])
        #expect(said.map { $0["ago"] as? Int } == [90, 0, 315_360_000])
        #expect(said.allSatisfy { $0["at"] == nil })
        #expect(said[1]["duration"] == nil && said[2]["position"] == nil)
    }

    /// What this device's own play left says "here", in that one word and
    /// only where it is so; nobody plays what was forgotten, and a server
    /// that says where something plays said no place.
    @Test func whatThisDevicePlaysSaysSoAndNothingElseDoes() async throws {
        let http = StubHTTPExchange(["POST \(places)": [.status(204)]])
        try await keeping(http).tell([
            Standing(playable: film, state: .left(position: 100, duration: 6000), at: Self.now, here: true),
            Standing(playable: episode, state: .watched(duration: nil), at: Self.now, here: true),
            Standing(playable: .film(titleID: "tt0025316"), state: .left(position: 5, duration: 6000), at: Self.now),
            Standing(playable: .film(titleID: "tt0000001"), state: .forgotten, at: Self.now, here: true),
        ], of: "everyone")
        let said = try #require(http.sent.first?.json["places"] as? [[String: Any]])
        #expect(said.map { $0["here"] as? Bool } == [true, true, nil, nil])
        #expect(said.allSatisfy { $0["here"] == nil || $0["here"] as? Bool == true })
        let answered = #"{"mark":"0","places":[{"title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"watched","ago":1,"here":true}]}"#
        await #expect(throws: Failure.self) { try await changed(Data(answered.utf8)) }
    }

    /// What the contract has no place for is told to nobody: a title that
    /// is known by no id of the catalogue's, a second outside its film.
    @Test func whatTheContractHasNoPlaceForIsNotTold() async throws {
        let http = StubHTTPExchange(["POST \(places)": [.status(204)]])
        let kept = try keeping(http)
        #expect(kept.keeps(film) && kept.keeps(episode))
        #expect(!kept.keeps(.film(titleID: "a-file")) && !kept.keeps(.episode(seriesID: "tt0108778", season: 1, number: 0)))
        try await kept.tell([
            Standing(playable: .film(titleID: "a-file"), state: .watched(duration: nil), at: Self.now),
            Standing(playable: film, state: .left(position: 7000, duration: 6000), at: Self.now),
            Standing(playable: film, state: .left(position: 10, duration: 200_000), at: Self.now),
        ], of: "everyone")
        #expect(http.sent.isEmpty)
        try await kept.tell([Standing(playable: .film(titleID: "a-file"), state: .forgotten, at: Self.now), Standing(playable: film, state: .forgotten, at: Self.now)],
                            of: "everyone")
        #expect((http.sent.first?.json["places"] as? [Any])?.count == 1)
        // And more than are taken at once are not sent as one.
        let many = (1...21).map { Standing(playable: .episode(seriesID: "tt0108778", season: 1, number: $0), state: .watched(duration: nil), at: Self.now) }
        await #expect(throws: Failure.self) { try await kept.tell(many, of: "everyone") }
        #expect(http.sent.count == 1 && kept.atOnce == 20)
    }

    @Test func aMarkIsSaidBackAsItCameAndWhatIsNoneIsNotSaid() async throws {
        let nothing = #"{"places":[],"mark":"3f9a1c0b7d2e4f60-42"}"#
        let http = StubHTTPExchange(["GET \(places)?since=3f9a1c0b7d2e4f60-41": [.status(200, nothing)], "GET \(places)": [.status(200, nothing), .status(200, nothing)]])
        let kept = try keeping(http)
        #expect(try await kept.changed(since: "3f9a1c0b7d2e4f60-41", of: "everyone").mark == "3f9a1c0b7d2e4f60-42")
        _ = try await kept.changed(since: nil, of: "everyone")
        _ = try await kept.changed(since: "x&profile=../other", of: "everyone")
        #expect(http.sent.map(\.line) == ["GET \(places)?since=3f9a1c0b7d2e4f60-41", "GET \(places)", "GET \(places)"])
        #expect(http.sent.allSatisfy { $0.body == nil })
    }

    @Test func whatIsNoIdOfTheContractsIsInNoAddress() async throws {
        let http = StubHTTPExchange()
        let kept = try keeping(http)
        await #expect(throws: Failure.self) { try await kept.tell([Standing(playable: film, state: .forgotten, at: Self.now)], of: "../device") }
        await #expect(throws: Failure.self) { _ = try await kept.changed(since: nil, of: "every/one") }
        #expect(http.sent.isEmpty)
    }

    @Test func theServersWordsForPlacesItDoesNotTake() async throws {
        func told(_ status: Int, _ word: String) async throws {
            try await keeping(StubHTTPExchange(["POST \(places)": [.status(status, #"{"error":{"word":"\#(word)"}}"#)]]))
                .tell([Standing(playable: film, state: .forgotten, at: Self.now)], of: "everyone")
        }
        func asked(_ status: Int, _ word: String) async throws {
            _ = try await keeping(StubHTTPExchange(["GET \(places)": [.status(status, #"{"error":{"word":"\#(word)"}}"#)]])).changed(since: nil, of: "everyone")
        }
        await #expect(throws: StandingRefusal.busy) { try await told(429, "busy") }
        await #expect(throws: StandingRefusal.noSuchProfile) { try await told(404, "not-found") }
        await #expect(throws: StandingRefusal.noSuchProfile) { try await asked(404, "not-found") }
        await #expect(throws: Failure.self) { try await told(400, "refused") }
        await #expect(throws: Failure.self) { try await told(403, "guest-over") }
        await #expect(throws: Failure.self) { try await asked(401, "not-paired") }
        await #expect(throws: Failure.self) { try await asked(500, "failed") }
    }

    @Test func itIsTheSameServerAsTheProfilesAndALinkThatOpensNothingAsksNobody() throws {
        let ways = EcranWays(http: StubHTTPExchange())
        #expect(try #require(ways.standings(on: link.serverLink)).server == ways.people(on: link.serverLink)?.server)
        #expect(ways.standings(on: link.parted.serverLink) == nil)
    }
}
