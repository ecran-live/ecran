import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// The history of a profile's plays on an Ecran server, held to the
/// contract's own example files: what the server's tests are held to as
/// well.
@Suite struct EcranHistoryTests {
    private static let now = Date(timeIntervalSince1970: 1_897_000_000)
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let history = "https://10.0.0.2:32726/v1/profiles/everyone/history"
    private let film = Playable.film(titleID: "tt0063350")
    private let episode = Playable.episode(seriesID: "tt0108778", season: 2, number: 5)

    private func ago(_ seconds: Double) -> Date { Self.now.addingTimeInterval(-seconds) }

    /// The ways' own, told the time: a test's clock stands.
    private func keeping(_ http: StubHTTPExchange) throws -> EcranHistory {
        var history = try #require(EcranWays(http: http).history(on: link.serverLink) as? EcranHistory)
        history.now = { Self.now }
        return history
    }

    private func page(_ body: Data, before mark: String? = nil) async throws -> HistoryPage {
        let at = "GET \(history)" + (mark.map { "?before=\($0)" } ?? "")
        return try await keeping(StubHTTPExchange([at: [.status(200, String(decoding: body, as: UTF8.self))]])).page(before: mark, of: "everyone")
    }

    @Test func everyGoodExampleOfAPageIsRead() async throws {
        let mac = HistoryLine.Device(name: "A Mac", platform: "macos")
        #expect(try await page(Examples.good("history", "the-newest")) == HistoryPage(lines: [
            HistoryLine(id: "5c1e0a9b3d7f2e48", playable: film, reach: .left(position: 2710.5, duration: 5760), began: ago(1800), device: mac, here: true),
            HistoryLine(id: "0b6d2f8a4c1e9a37", playable: episode, reach: .watched(duration: 1320), began: ago(93600),
                        device: HistoryLine.Device(name: "The television", platform: "tvos")),
        ], more: "1798761600000000000-0b6d2f8a4c1e9a37"))
        #expect(try await page(Examples.good("history", "the-last-of-them")) == HistoryPage(lines: [
            HistoryLine(id: "9e4a7c2b1d0f6835", playable: film, reach: .watched(duration: nil), began: ago(31_536_000)),
        ]))
        #expect(try await page(Examples.good("history", "nothing-played-yet")) == HistoryPage(lines: []))
        for example in try Examples.all("history", "good") {
            _ = try await page(example.data)
        }
        // And every good line, in a page of its own.
        for example in try Examples.all("history-line", "good") {
            let read = try await page(Data(#"{"lines":["#.utf8) + example.data + Data("]}".utf8))
            #expect(read.lines.count == 1, "\(example.name)")
        }
    }

    @Test func everyBadExampleIsNoAnswer() async throws {
        for example in try Examples.all("history", "bad") {
            await #expect(throws: Failure.self, "\(example.name)") { try await page(example.data) }
        }
        // A page with a line that is none is no answer, though the others
        // in it are good.
        let good = try Examples.good("history-line", "a-film-left")
        for example in try Examples.all("history-line", "bad") {
            let body = Data(#"{"lines":["#.utf8) + good + Data(",".utf8) + example.data + Data("]}".utf8)
            await #expect(throws: Failure.self, "\(example.name)") { try await page(body) }
        }
        // What the contract says in words: a play left outside its length,
        // a device that runs what is no word, a name that is none.
        for line in [
            #"{"id":"5c1e0a9b3d7f2e48","title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"left","position":5761,"duration":5760,"ago":1}"#,
            #"{"id":"5c1e0a9b3d7f2e48","title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"watched","ago":1,"device":{"name":"A Mac","platform":"macOS 27"}}"#,
            #"{"id":"5c1e0a9b3d7f2e48","title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"watched","ago":1,"device":{"name":""}}"#,
            #"{"id":"5c1e0a9b3d7f2e48","title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"watched","ago":-5}"#,
            #"{"id":"5C1E0A9B3D7F2E48","title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"watched","ago":1}"#,
        ] {
            await #expect(throws: Failure.self, "\(line)") { try await page(Data(#"{"lines":[\#(line)]}"#.utf8)) }
        }
    }

    /// A line says how long ago its play began, and this device reads that
    /// into its own clock: no moment of a clock is on the wire.
    @Test func aLineBeganSoLongAgoByThisDevicesClock() async throws {
        let read = try await page(Data(#"{"lines":[{"id":"5c1e0a9b3d7f2e48","title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"watched","ago":90}]}"#.utf8))
        #expect(read.lines.first?.began == ago(90) && read.lines.first?.here == false && read.lines.first?.device == nil)
    }

    @Test func aMarkIsSaidBackAsItCameAndWhatIsNoneIsNotSaid() async throws {
        let nothing = #"{"lines":[]}"#
        let mark = "1798761600000000000-0b6d2f8a4c1e9a37"
        let http = StubHTTPExchange(["GET \(history)?before=\(mark)": [.status(200, nothing)], "GET \(history)": [.status(200, nothing), .status(200, nothing)]])
        let kept = try keeping(http)
        _ = try await kept.page(before: mark, of: "everyone")
        _ = try await kept.page(before: nil, of: "everyone")
        _ = try await kept.page(before: "x&profile=../other", of: "everyone")
        #expect(http.sent.map(\.line) == ["GET \(history)?before=\(mark)", "GET \(history)", "GET \(history)"])
        #expect(http.sent.allSatisfy { $0.body == nil && $0.headers["Authorization"] == "Bearer \(PairingServer.credential)" })
    }

    @Test func aLineAndAllOfThemAreForgottenByTheirAddresses() async throws {
        let http = StubHTTPExchange(["DELETE \(history)/5c1e0a9b3d7f2e48": [.status(204)], "DELETE \(history)": [.status(204)]])
        let kept = try keeping(http)
        try await kept.forget(line: "5c1e0a9b3d7f2e48", of: "everyone")
        try await kept.forgetAll(of: "everyone")
        #expect(http.sent.map(\.line) == ["DELETE \(history)/5c1e0a9b3d7f2e48", "DELETE \(history)"])
        #expect(http.sent.allSatisfy { $0.body == nil && $0.headers["Authorization"] == "Bearer \(PairingServer.credential)" })
    }

    @Test func whatIsNoIdOfTheContractsIsInNoAddress() async throws {
        let http = StubHTTPExchange()
        let kept = try keeping(http)
        await #expect(throws: Failure.self) { _ = try await kept.page(before: nil, of: "every/one") }
        await #expect(throws: Failure.self) { try await kept.forgetAll(of: "../device") }
        await #expect(throws: Failure.self) { try await kept.forget(line: "5c1e0a9b3d7f2e48", of: "../device") }
        for line in ["", "../places", "5C1E0A9B3D7F2E48", "5c1e0a9b3d7f2e4", "5c1e0a9b3d7f2e48?x"] {
            await #expect(throws: Failure.self, "\(line)") { try await kept.forget(line: line, of: "everyone") }
        }
        #expect(http.sent.isEmpty)
    }

    @Test func theServersWordsForAHistoryItDoesNotGiveOrChange() async throws {
        func asked(_ status: Int, _ word: String) async throws {
            _ = try await keeping(StubHTTPExchange(["GET \(history)": [.status(status, #"{"error":{"word":"\#(word)"}}"#)]])).page(before: nil, of: "everyone")
        }
        func forgot(_ status: Int, _ word: String) async throws {
            try await keeping(StubHTTPExchange(["DELETE \(history)": [.status(status, #"{"error":{"word":"\#(word)"}}"#)]])).forgetAll(of: "everyone")
        }
        func forgotOne(_ status: Int, _ word: String) async throws {
            try await keeping(StubHTTPExchange(["DELETE \(history)/5c1e0a9b3d7f2e48": [.status(status, #"{"error":{"word":"\#(word)"}}"#)]]))
                .forget(line: "5c1e0a9b3d7f2e48", of: "everyone")
        }
        await #expect(throws: StandingRefusal.busy) { try await forgot(429, "busy") }
        await #expect(throws: StandingRefusal.busy) { try await forgotOne(429, "busy") }
        await #expect(throws: StandingRefusal.noSuchProfile) { try await asked(404, "not-found") }
        await #expect(throws: StandingRefusal.noSuchProfile) { try await forgot(404, "not-found") }
        await #expect(throws: Failure.self) { try await asked(400, "refused") }
        await #expect(throws: Failure.self) { try await asked(401, "not-paired") }
        await #expect(throws: Failure.self) { try await forgotOne(403, "guest-over") }
        await #expect(throws: Failure.self) { try await asked(500, "failed") }
    }
}
