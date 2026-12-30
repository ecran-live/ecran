import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// A first start from an app, against a real server that has no owner: the
/// repository's own stage, left at its first start, whose word is handed
/// on by whoever started it and said nowhere.
///
/// It is one test: each part stands on what the one before it left at the
/// server, which has one first start and takes one device by it.
@Suite(.enabled(if: Stage.withNoOwner != nil, "no stage with no owner: `pnpm --filter @ecran/mac e2e:kit` starts one, after the other two"),
       .serialized, .timeLimit(.minutes(1)))
struct NoOwnerStageTests {
    private static let http = URLSessionHTTPExchange(userAgent: "EcranKit-tests", followsRedirects: false)

    @Test func itsWordPairsTheServersFirstDeviceAndNothingElseDoes() async throws {
        let stage = try #require(Stage.withNoOwner)
        let word = try #require(Stage.word.flatMap { FirstStartWord(typed: $0) })
        let address = try ServerAddress(typed: stage.server)
        let log = RecordingLog()
        let way = EcranFirstStart(http: Self.http, device: "The kit's tests, at a first start", log: log)

        // It is a server as any other to whoever asks what it is, and says
        // that it has no owner where an app asks that.
        try await EcranPairing(http: Self.http, device: "The kit's tests", log: log).look(at: address)
        #expect(try await way.state(at: address) == .open)

        // Another word proves nothing: the app stops at the server's
        // answer, and nothing is paired.
        let another = try #require(FirstStartWord(typed: String(word.plain.map { $0 == "A" ? "B" : "A" })))
        await #expect(throws: FirstStartFault.notTheWord) { _ = try await way.start(at: address, named: nil, word: another) }
        #expect(try await way.state(at: address) == .open)

        // Its own word pairs this device, and hands over the server's key
        // and a credential that the server takes.
        let link = try await way.start(at: address, named: "Ecran on a stage", word: word)
        let ways = EcranWays(http: Self.http)
        let rows = try #require(ways.rows(on: link))
        _ = try await rows.rows()

        // The page its owner is made at is the server's own, over TLS held
        // to that key, the word in its field. Nobody is the owner yet.
        let pages = try #require(ways.pages(on: link))
        let key = try #require(pages.heldTo.flatMap { HeldKey($0) })
        let first = way.page(for: word, of: pages)
        #expect(PagesRule(first).way(to: first.address) == .here)
        let page = try await Self.http.held(to: key).send("GET", first.address, headers: ["Accept": "text/html"], body: nil, timeout: 8)
        let drawn = String(decoding: page.body, as: UTF8.self)
        #expect(page.status == 200 && drawn.contains("Make this server yours") && drawn.contains(word.written))
        // Its form is answered where the kit says the page is still that
        // one: the app reads no page, and this test holds the two together.
        #expect(drawn.contains("action=\"\(EcranFirstStart.formsPath)\""))
        #expect(first.ownerIsMadeAt == [EcranFirstStart.formsPath])
        #expect(try await way.state(at: address) == .open)

        // One device a first start: no other is answered, the word or not.
        let second = EcranFirstStart(http: Self.http, device: "Another device", log: log)
        await #expect(throws: FirstStartFault.takesNoWord) { _ = try await second.start(at: address, named: nil, word: word) }

        // The word is in no line of the log.
        #expect(log.lines.allSatisfy { !$0.contains(word.plain) && !$0.contains(word.written) })
    }
}
