import Domain
import Foundation
import Networking
import Testing
import TestSupport
@testable import Trakt

/// The watch history shared with Trakt: what is sent and what is made
/// of the answers, by Trakt's documented shapes.
@Suite struct TraktSharingTests {
    private static let now = Date(timeIntervalSince1970: 1_797_000_000)
    private let pass = SharingPass(access: "access-1", renewal: "renewal-1", expires: now.addingTimeInterval(3600))
    private let ultron = Title(id: "tt2395427", kind: .film, name: "Avengers: Age of Ultron", year: "2015")
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", year: "1994–2004")

    private func trakt(_ exchange: StubHTTPExchange) -> TraktSharing {
        TraktSharing(clientID: "client-id", exchange: exchange) { Self.now }
    }

    // MARK: signing in

    @Test func aCodeIsAskedForWithTheAppsIdAndNoSecret() async throws {
        let exchange = StubHTTPExchange(["POST https://auth.trakt.tv/oauth/device/code": [.status(200, """
        {"device_code":"device-secret","user_code":"5055CC52","verification_url":"https://auth.trakt.tv/activate","expires_in":600,"interval":5}
        """)]])
        let code = try await trakt(exchange).signInCode()
        #expect(code == SignInCode(secret: "device-secret", code: "5055CC52", address: URL(string: "https://auth.trakt.tv/activate")!,
                                   expires: Self.now.addingTimeInterval(600), every: 5))
        let sent = try #require(exchange.sent.first)
        #expect(sent.json as? [String: String] == ["client_id": "client-id"])
        #expect(sent.headers["trakt-api-key"] == "client-id")
        #expect(sent.headers["trakt-api-version"] == "2")
        #expect(sent.headers["Content-Type"] == "application/json")
        #expect(sent.headers["Authorization"] == nil)
    }

    @Test func anAppTraktDoesNotKnowIsSaidSoAndNotAsASignInThatRanOut() async throws {
        // As Trakt answers a client id it has no app for (it was asked).
        let exchange = StubHTTPExchange(["POST https://auth.trakt.tv/oauth/device/code": [.status(401, #"{"error":"invalid_client","error_description":"client not found"}"#)]])
        await #expect(throws: Failure("Trakt does not know the app this build was registered as.", .appNotKnown, from: .sharing)) {
            _ = try await trakt(exchange).signInCode()
        }
    }

    @Test(arguments: [(400, SignInStep.waiting), (429, .slowDown), (418, .refused), (410, .expired), (409, .expired), (404, .expired)])
    func whatTheAnswerToTheCodeMeans(status: Int, step: SignInStep) async throws {
        let exchange = StubHTTPExchange(["POST https://auth.trakt.tv/oauth/device/token": [.status(status)]])
        let code = SignInCode(secret: "device-secret", code: "5055CC52", address: URL(string: "https://auth.trakt.tv/activate")!,
                              expires: Self.now.addingTimeInterval(600), every: 5)
        #expect(try await trakt(exchange).signIn(with: code) == step)
        #expect(exchange.sent.first?.json as? [String: String] == ["code": "device-secret", "client_id": "client-id"])
    }

    @Test func aCodeThatWasEnteredGivesAPassThatRunsOutWhenTraktSays() async throws {
        let exchange = StubHTTPExchange(["POST https://auth.trakt.tv/oauth/device/token": [.status(200, """
        {"access_token":"a","token_type":"bearer","expires_in":86400,"refresh_token":"r","scope":"public","created_at":1797000100}
        """)]])
        let code = SignInCode(secret: "s", code: "c", address: URL(string: "https://auth.trakt.tv/activate")!, expires: Self.now, every: 5)
        #expect(try await trakt(exchange).signIn(with: code)
            == .signedIn(SharingPass(access: "a", renewal: "r", expires: Date(timeIntervalSince1970: 1_797_000_100 + 86400))))
    }

    @Test func aPassIsRenewedWithItsRenewalAndARefusalIsSignedOut() async throws {
        let exchange = StubHTTPExchange(["POST https://auth.trakt.tv/oauth/token": [
            .status(200, #"{"access_token":"a2","expires_in":604800,"refresh_token":"r2","created_at":1797000000}"#),
            .status(400, #"{"error":"invalid_grant"}"#),
        ]])
        let renewed = try await trakt(exchange).renew(pass)
        #expect(renewed == SharingPass(access: "a2", renewal: "r2", expires: Self.now.addingTimeInterval(604_800)))
        #expect(exchange.sent.first?.json as? [String: String]
            == ["refresh_token": "renewal-1", "client_id": "client-id", "grant_type": "refresh_token", "redirect_uri": "urn:ietf:wg:oauth:2.0:oob"])
        await #expect(throws: Failure("Trakt no longer takes this sign-in: somebody has to sign in again.", .signedOut, from: .sharing)) {
            try await trakt(exchange).renew(renewed)
        }
    }

    @Test func theAccountsNameIsItsUsername() async throws {
        let exchange = StubHTTPExchange(["GET https://api.trakt.tv/users/settings": [.status(200, #"{"user":{"username":"sofa","name":"The Sofa"},"limits":{}}"#)]])
        #expect(try await trakt(exchange).accountName(pass) == "sofa")
        #expect(exchange.sent.first?.headers["Authorization"] == "Bearer access-1")
    }

    // MARK: telling

    @Test func aFilmIsToldByItsIMDbIdWithItsNameAndYear() async throws {
        let exchange = StubHTTPExchange(["POST https://api.trakt.tv/scrobble/start": [.status(201, "{}")]])
        try await trakt(exchange).tell(.playing, of: SharedPlay(playable: .film(titleID: ultron.id), title: ultron, part: 0.25), pass: pass)
        let body = try #require(exchange.sent.first?.json)
        #expect(body["progress"] as? Double == 25)
        let movie = try #require(body["movie"] as? [String: Any])
        #expect(movie["title"] as? String == "Avengers: Age of Ultron")
        #expect(movie["year"] as? Int == 2015)
        #expect(movie["ids"] as? [String: String] == ["imdb": "tt2395427"])
        #expect(body["episode"] == nil)
    }

    @Test func anEpisodeIsToldByTraktsOwnIdForItAskedForByItsNumbers() async throws {
        let exchange = StubHTTPExchange([
            "GET https://api.trakt.tv/shows/tt0108778/seasons/10/episodes/1": [.status(200, #"{"season":10,"number":1,"title":"One","ids":{"trakt":73640,"tvdb":303821}}"#)],
            "POST https://api.trakt.tv/scrobble/pause": [.status(201, "{}")],
        ])
        try await trakt(exchange).tell(.left, of: SharedPlay(playable: .episode(seriesID: friends.id, season: 10, number: 1), title: friends, part: 0.4), pass: pass)
        #expect(exchange.sent.map(\.line) == ["GET https://api.trakt.tv/shows/tt0108778/seasons/10/episodes/1", "POST https://api.trakt.tv/scrobble/pause"])
        let body = try #require(exchange.sent.last?.json)
        #expect(body["progress"] as? Double == 40)
        #expect((body["episode"] as? [String: Any])?["ids"] as? [String: Int] == ["trakt": 73640])
        #expect(body["movie"] == nil)
    }

    @Test func anEpisodeTraktDoesNotKnowIsNotToldAndNotGuessed() async throws {
        let exchange = StubHTTPExchange()
        await #expect(throws: Failure("Trakt does not know this film or episode.", .notKnownThere, from: .sharing)) {
            try await trakt(exchange).tell(.playing, of: SharedPlay(playable: .episode(seriesID: friends.id, season: 6, number: 13), title: friends, part: 0.1), pass: pass)
        }
        #expect(exchange.sent.count == 1, "nothing was told after the episode was not found")
    }

    @Test func aFinishedPlayIsToldAboveWhereTraktCountsItWatchedAndALeftOneWhereItStands() async throws {
        let film = SharedPlay(playable: .film(titleID: ultron.id), title: ultron, part: 0.62)
        #expect(TraktSharing.percent(of: film, at: .finished) == 90)
        #expect(TraktSharing.percent(of: film, at: .left) == 62)
        #expect(TraktSharing.percent(of: SharedPlay(playable: film.playable, title: ultron, part: 0.957), at: .finished) == 95.7)
        // Left at 85 %, before its credits: Trakt keeps the place and marks nothing, since it is told as a pause.
        let exchange = StubHTTPExchange(["POST https://api.trakt.tv/scrobble/pause": [.status(201, "{}")], "POST https://api.trakt.tv/scrobble/stop": [.status(201, "{}")]])
        try await trakt(exchange).tell(.left, of: SharedPlay(playable: film.playable, title: ultron, part: 0.85), pass: pass)
        try await trakt(exchange).tell(.finished, of: film, pass: pass)
        #expect(exchange.sent.map(\.line) == ["POST https://api.trakt.tv/scrobble/pause", "POST https://api.trakt.tv/scrobble/stop"])
    }

    @Test(arguments: [409, 422])
    func aPlayToldAlreadyOrTooShortToKeepIsNoFailure(status: Int) async throws {
        let exchange = StubHTTPExchange(["POST https://api.trakt.tv/scrobble/stop": [.status(status)]])
        try await trakt(exchange).tell(.finished, of: SharedPlay(playable: .film(titleID: ultron.id), title: ultron, part: 1), pass: pass)
    }

    @Test func aPassTraktNoLongerTakesIsSignedOutAndALimitIsSaid() async throws {
        let play = SharedPlay(playable: .film(titleID: ultron.id), title: ultron, part: 0.5)
        let refused = StubHTTPExchange(["POST https://api.trakt.tv/scrobble/start": [.status(401)]])
        await #expect(throws: Failure("Trakt no longer takes this sign-in: somebody has to sign in again.", .signedOut, from: .sharing)) {
            try await trakt(refused).tell(.playing, of: play, pass: pass)
        }
        let full = StubHTTPExchange(["POST https://api.trakt.tv/scrobble/start": [.status(420)]])
        await #expect(throws: Failure("The Trakt account is at a limit of its plan.", .accountLimit, from: .sharing)) {
            try await trakt(full).tell(.playing, of: play, pass: pass)
        }
        let silent = StubHTTPExchange(["POST https://api.trakt.tv/scrobble/start": [.failure(.timedOut(seconds: 15))]])
        await #expect(throws: Failure("Trakt did not answer within 15 s.", .timedOut(seconds: 15), from: .sharing)) {
            try await trakt(silent).tell(.playing, of: play, pass: pass)
        }
    }

    @Test func playsNotToldWhenTheyEndedAreAddedWithWhenTheyWere() async throws {
        let exchange = StubHTTPExchange(["POST https://api.trakt.tv/sync/history": [.status(201, #"{"added":{"movies":1,"episodes":2},"not_found":{}}"#)]])
        let at = Date(timeIntervalSince1970: 1_796_990_000)
        try await trakt(exchange).tell(finished: [
            UntoldFinish(playable: .film(titleID: "tt2395427"), at: at),
            UntoldFinish(playable: .episode(seriesID: "tt0108778", season: 10, number: 2), at: at),
            UntoldFinish(playable: .episode(seriesID: "tt0108778", season: 10, number: 1), at: at.addingTimeInterval(-1800)),
            UntoldFinish(playable: .film(titleID: "address:a-file.mkv"), at: at),
        ], pass: pass)
        let body = try #require(exchange.sent.first?.json)
        let movies = try #require(body["movies"] as? [[String: Any]])
        #expect(movies.count == 1)
        #expect(movies[0]["ids"] as? [String: String] == ["imdb": "tt2395427"])
        #expect(movies[0]["watched_at"] as? String == TraktWire.text(at))
        #expect(TraktWire.text(Date(timeIntervalSince1970: 86400.5)) == "1970-01-02T00:00:00.500Z")
        let shows = try #require(body["shows"] as? [[String: Any]])
        #expect(shows.count == 1)
        let season = try #require((shows[0]["seasons"] as? [[String: Any]])?.first)
        #expect(season["number"] as? Int == 10)
        #expect((season["episodes"] as? [[String: Any]])?.compactMap { $0["number"] as? Int } == [2, 1])
        // Nothing this app could name to Trakt: nothing is sent.
        let none = StubHTTPExchange()
        try await trakt(none).tell(finished: [UntoldFinish(playable: .film(titleID: "address:a-file.mkv"), at: at)], pass: pass)
        #expect(none.sent.isEmpty)
    }

    // MARK: reading back

    @Test func theMarksAreTheNewestOfFilmsAndEpisodes() async throws {
        let exchange = StubHTTPExchange(["GET https://api.trakt.tv/sync/last_activities": [.status(200, """
        {"all":"2026-12-13T17:04:52.000Z",
         "movies":{"watched_at":"2026-12-13T14:20:00.000Z","paused_at":"2026-12-13T17:04:52.000Z"},
         "episodes":{"watched_at":"2026-12-13T16:00:00.000Z","paused_at":"2026-12-10T10:00:00.000Z"}}
        """)]])
        let marks = try await trakt(exchange).marks(pass: pass)
        #expect(marks.finished == TraktWire.date("2026-12-13T16:00:00.000Z"))
        #expect(marks.left == TraktWire.date("2026-12-13T17:04:52.000Z"))
    }

    @Test func whatWasFinishedElsewhereIsReadWithWhatThisAppCanAskFor() async throws {
        let exchange = StubHTTPExchange(["GET https://api.trakt.tv/sync/history?page=1&limit=100": [.status(200, """
        [{"id":1,"watched_at":"2026-12-13T14:20:00.000Z","action":"scrobble","type":"movie",
          "movie":{"title":"Avengers: Age of Ultron","year":2015,"ids":{"trakt":1,"slug":"x","imdb":"tt2395427","tmdb":99861}}},
         {"id":2,"watched_at":"2026-12-12T20:00:00Z","action":"watch","type":"episode",
          "episode":{"season":10,"number":1,"title":"One","ids":{"trakt":73640}},
          "show":{"title":"Friends","year":1994,"ids":{"trakt":2,"imdb":"tt0108778"}}},
         {"id":3,"watched_at":"2026-12-12T19:00:00.000Z","action":"watch","type":"movie","movie":{"title":"No IMDb","year":2020,"ids":{"trakt":3}}},
         {"id":4,"watched_at":"2026-12-12T18:00:00.000Z","action":"watch","type":"season"}]
        """)]])
        let plays = try await trakt(exchange).finished(since: nil, pass: pass)
        #expect(plays == [
            PlayedElsewhere(playable: .film(titleID: "tt2395427"), name: "Avengers: Age of Ultron", state: .finished,
                            at: TraktWire.date("2026-12-13T14:20:00.000Z")!),
            PlayedElsewhere(playable: .episode(seriesID: "tt0108778", season: 10, number: 1), name: "Friends", state: .finished,
                            at: TraktWire.date("2026-12-12T20:00:00Z")!),
        ])
    }

    @Test func whatWasFinishedSinceTheLastLookIsAskedForPageAfterPage() async throws {
        let since = TraktWire.date("2026-12-13T14:20:00.000Z")!
        let play = #"{"id":1,"watched_at":"2026-12-13T15:00:00.000Z","type":"movie","movie":{"title":"A","year":2015,"ids":{"imdb":"tt2395427"}}}"#
        let full = "[" + Array(repeating: play, count: 100).joined(separator: ",") + "]"
        let base = "GET https://api.trakt.tv/sync/history?page="
        let exchange = StubHTTPExchange([
            "\(base)1&limit=100&start_at=2026-12-13T14:20:00.000Z": [.status(200, full, headers: ["x-pagination-page-count": "2"])],
            "\(base)2&limit=100&start_at=2026-12-13T14:20:00.000Z": [.status(200, "[\(play)]", headers: ["x-pagination-page-count": "2"])],
        ])
        #expect(try await trakt(exchange).finished(since: since, pass: pass).count == 101)
        #expect(exchange.sent.count == 2)
    }

    @Test func aPlaceLeftElsewhereIsAPartOfTheWholeWithHowLongTraktSaysItRuns() async throws {
        let exchange = StubHTTPExchange(["GET https://api.trakt.tv/sync/playback?extended=full&limit=100": [.status(200, """
        [{"progress":41.5,"paused_at":"2026-12-13T17:04:52.000Z","id":13,"type":"movie",
          "movie":{"title":"Avengers: Infinity War","year":2018,"runtime":149,"ids":{"imdb":"tt4154756"}}},
         {"progress":10,"paused_at":"2026-12-13T12:00:00.000Z","id":14,"type":"episode",
          "episode":{"season":6,"number":5,"ids":{"trakt":5}},"show":{"title":"JoJo's Bizarre Adventure","ids":{"imdb":"tt2359704"}}}]
        """)]])
        let places = try await trakt(exchange).left(pass: pass)
        #expect(places == [
            PlayedElsewhere(playable: .film(titleID: "tt4154756"), name: "Avengers: Infinity War", state: .left(part: 0.415, runtime: 8940),
                            at: TraktWire.date("2026-12-13T17:04:52.000Z")!),
            PlayedElsewhere(playable: .episode(seriesID: "tt2359704", season: 6, number: 5), name: "JoJo's Bizarre Adventure",
                            state: .left(part: 0.1, runtime: nil), at: TraktWire.date("2026-12-13T12:00:00.000Z")!),
        ])
    }

    @Test func anAnswerThatIsNotWhatWasAskedForIsSaidSoWithoutItsAddress() async throws {
        let exchange = StubHTTPExchange(["GET https://api.trakt.tv/sync/last_activities": [.status(200, "<html>")]])
        await #expect(throws: Failure("Trakt sent an answer this app cannot read.", .unreadable, from: .sharing)) {
            _ = try await trakt(exchange).marks(pass: pass)
        }
    }
}
