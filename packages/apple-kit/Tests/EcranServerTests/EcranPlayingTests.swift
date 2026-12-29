import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// What a paired device asks and tells of the version that plays.
@Suite struct EcranPlayingTests {
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!).serverLink
    private let skip = "POST https://10.0.0.2:32726/v1/skip", told = "POST https://10.0.0.2:32726/v1/started"
    private let reference = String(repeating: "aB3-_", count: 20)

    private func request(_ address: String?) -> PlaybackRequest {
        PlaybackRequest(playable: .episode(seriesID: "tt0108778", season: 10, number: 1),
                        row: StreamRow(id: 0, delivery: .ownFile, source: "", resolution: nil, release: "An episode", url: address.flatMap(URL.init)),
                        heading: "An episode")
    }
    private var playing: PlaybackRequest { request("https://10.0.0.2:32726/v1/play/\(reference)") }

    private func times(_ body: String) async throws -> SkipTimes? {
        try await EcranWays(http: StubHTTPExchange([skip: [.status(200, body)]])).skips(on: link).times(for: playing)
    }

    @Test func thePartsAreAskedByTheVersionsReferenceAlone() async throws {
        let body = String(decoding: try Examples.good("skip", "an-intro-and-the-credits"), as: UTF8.self)
        let http = StubHTTPExchange([skip: [.status(200, body)]])
        let times = try await EcranWays(http: http).skips(on: link).times(for: playing)
        #expect(times == SkipTimes(intro: .init(start: 118.5, end: 162, by: .sound, agreed: 3), settled: false, credits: .init(start: 1275.4, by: .black)))
        let sent = try #require(http.sent.first)
        #expect(sent.json as? [String: String] == ["play": reference])
        #expect(sent.headers["Authorization"] == "Bearer \(PairingServer.credential)")
    }

    /// Times from elsewhere are the crowd's: a button, never by itself.
    @Test func whatIsNotThisFilesOwnIsTheLeastSureWord() async throws {
        #expect(try await times(String(decoding: Examples.good("skip", "from-elsewhere"), as: UTF8.self))
            == SkipTimes(intro: .init(start: 30, end: 75.5, by: .crowd), recap: .init(start: 0, end: 28, by: .crowd)))
        #expect(try await times(#"{"parts":[{"kind":"intro","start":3,"end":9,"own":false,"agreed":9}],"pending":[]}"#)?.intro?.agreed == 0)
        // Found in this file, though not by other episodes: its own all the same.
        #expect(try await times(#"{"parts":[{"kind":"intro","start":3,"end":9,"own":true}],"pending":[]}"#)?.intro == .init(start: 3, end: 9, by: .sound))
    }

    @Test func creditsAreTakenOnlyWhereTheyAreThisFilesOwn() async throws {
        func credits(_ more: String) async throws -> SkipTimes.Credits? {
            try await times(#"{"parts":[{"kind":"credits","start":1200,\#(more)}],"pending":[]}"#)?.credits
        }
        #expect(try await credits(#""own":false,"over":"black""#) == nil)
        #expect(try await credits(#""own":true,"over":"scene""#) == .init(start: 1200, by: .cut))
        #expect(try await credits(#""own":true,"end":1290"#) == .init(start: 1200, by: .unsaid))
    }

    @Test func whatIsStillLookedForIsAskedForAgain() async throws {
        let pending: [(String, Bool, Bool)] = [(#""intro""#, false, true), (#""recap""#, false, true), (#""credits""#, true, false), ("", true, true)]
        for (kinds, settled, creditsSettled) in pending {
            let times = try #require(try await times(#"{"parts":[],"pending":[\#(kinds)]}"#))
            #expect(times.settled == settled && times.creditsSettled == creditsSettled, "\(kinds)")
        }
    }

    @Test func aPartThatEndsBeforeItBeginsIsNone() async throws {
        #expect(try await times(#"{"parts":[{"kind":"intro","start":9,"end":3,"own":true}],"pending":[]}"#)?.intro == nil)
    }

    @Test func theServerIsToldOfAPlayByItsReferenceAlone() async throws {
        let http = StubHTTPExchange([told: [.status(204)]])
        try await EcranWays(http: http).tap(on: link).started(playing)
        #expect(http.sent.map(\.line) == [told])
        #expect(http.sent.first?.json as? [String: String] == ["play": reference])
        // Any other answer is not the server's yes.
        for status in [200, 410, 503] {
            let other = StubHTTPExchange([told: [.status(status)]])
            await #expect(throws: (any Error).self) { try await EcranWays(http: other).tap(on: link).started(playing) }
        }
    }

    /// A file of another server, or of no server: nobody is asked, and
    /// nobody is handed what is in its address.
    @Test(arguments: [nil, "http://10.0.0.3:32726/v1/play/aaaa", "https://10.0.0.2:32726/v1/play/", "https://10.0.0.2:32726/v1/play/aa/bb",
                      "https://10.0.0.2:32726/v1/play/aa?b=c", "http://10.0.0.2:32726/films/aaaa"])
    func aFileThatIsNotTheServersIsNotSpokenOf(address: String?) async throws {
        let http = StubHTTPExchange(), ways = EcranWays(http: http), request = request(address)
        #expect(try await ways.skips(on: link).times(for: request) == nil)
        await #expect(throws: Failure.self) { try await ways.tap(on: link).started(request) }
        #expect(http.sent.isEmpty)
    }

    @Test func aDeviceTakenBackIsFoundOutHereToo() async throws {
        let http = StubHTTPExchange([skip: [.status(401, #"{"error":{"word":"not-paired"}}"#)], told: [.status(401, #"{"error":{"word":"not-paired"}}"#)]])
        let ways = EcranWays(http: http), parted = Recorder<ServerLink>()
        ways.whenParted { parted.add($1) }
        await #expect { _ = try await ways.skips(on: link).times(for: playing) } throws: { ($0 as? Failure)?.reason == .notPaired }
        await #expect { try await ways.tap(on: link).started(playing) } throws: { ($0 as? Failure)?.reason == .notPaired }
        #expect(parted.all.count == 2 && parted.all.allSatisfy(\.isParted))
    }
}
