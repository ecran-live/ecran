import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// A first start from an app, the device's side: a word proved to a server
/// with no owner and by it, and what is then kept of the server.
@Suite struct EcranFirstStartTests {
    private let address = try! ServerAddress(typed: "10.0.0.2")
    private static let written = "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723"
    private let word = FirstStartWord(typed: EcranFirstStartTests.written)!
    private let another = FirstStartWord(typed: "ZZZZ-EFGH-2345-6723-ABCD-EFGH-2345-6723")!

    private func way(_ server: any HTTPExchange, log: RecordingLog = RecordingLog()) -> EcranFirstStart {
        EcranFirstStart(http: server, device: "The television", log: log, pause: { try await Task.sleep(for: .milliseconds(1)) })
    }

    private func json(_ data: Data) throws -> NSDictionary {
        let read = try JSONSerialization.jsonObject(with: data) as? NSDictionary
        return try #require(read)
    }

    @Test func aWordProvedPairsTheDeviceAndIsNeverSent() async throws {
        let server = FirstStartServer(word: word.plain), log = RecordingLog()
        let link = try await way(server, log: log).start(at: address, named: "Ecran", word: word)
        let kept = try #require(EcranLink(link))
        #expect(kept.address == address && kept.name == "Ecran")
        #expect(kept.credential?.text == PairingServer.credential && kept.key.text == PairingServer.key)
        #expect(server.introduced.count == 1 && server.introduced[0].contains("\"The television\""))
        #expect(server.sent("/v1/first-start").count == 1 && server.sent("/v1/first-start/proof").count == 1)
        // The word goes nowhere: not over the wire, in any way it is written, and not into the log.
        for said in server.everythingSent.map({ String(decoding: $0, as: UTF8.self) }) + log.lines {
            #expect(!said.uppercased().contains("ABCD") && !said.contains("2345") && !said.contains(PairingServer.credential))
        }
        #expect(server.credentialsSent.isEmpty)
    }

    /// A wrong word, and something that answers in the server's place: the
    /// app cannot tell them apart, and sends neither a proof nor its name.
    @Test func whatDoesNotProveTheWordIsSentNothingMore() async throws {
        let server = FirstStartServer(word: another.plain)
        await #expect(throws: FirstStartFault.notTheWord) { _ = try await way(server).start(at: address, named: nil, word: word) }
        #expect(server.sent("/v1/first-start").count == 1 && server.sent("/v1/first-start/proof").isEmpty)
        #expect(server.introduced.isEmpty)
    }

    @Test(arguments: ["closed", "owned"])
    func aServerThatRefusesTakesNoWordAndIsNotAskedAgain(stands: String) async throws {
        let server = FirstStartServer(word: word.plain, stands: stands)
        await #expect(throws: FirstStartFault.takesNoWord) { _ = try await way(server).start(at: address, named: nil, word: word) }
        #expect(server.sent("/v1/first-start").count == 1)
    }

    /// An answer is a try until its proof comes: the same ask is told the
    /// same and counted once, so it is that very ask that is sent again.
    @Test func whereNothingAnsweredTheSameAskIsSentAgain() async throws {
        let server = FirstStartServer(word: word.plain, astray: ["/v1/first-start": [.failure(.unreachable("no route")), .success(HTTPAnswer(status: 502))]])
        _ = try await way(server).start(at: address, named: nil, word: word)
        let asks = try server.sent("/v1/first-start").map(json)
        #expect(asks.count == 3 && Set(asks).count == 1)
    }

    @Test func whereNothingEverAnswersItSaysSoAfterAFewSends() async throws {
        let lost = [Result<HTTPAnswer, HTTPError>](repeating: .failure(.timedOut(seconds: 8)), count: 9)
        let server = FirstStartServer(word: word.plain, astray: ["/v1/first-start": lost])
        await #expect(throws: FirstStartFault.noAnswer) { _ = try await way(server).start(at: address, named: nil, word: word) }
        #expect(server.sent("/v1/first-start").count == 4)
    }

    @Test func anAnswerLostOnTheWayIsAskedForAgainWithTheSameProof() async throws {
        let server = FirstStartServer(word: word.plain, astray: ["/v1/first-start/proof": [.failure(.timedOut(seconds: 8)), .success(HTTPAnswer(status: 502))]])
        let link = try await way(server).start(at: address, named: nil, word: word)
        #expect(EcranLink(link)?.credential != nil)
        let proofs = try server.sent("/v1/first-start/proof").map(json)
        #expect(proofs.count == 3 && Set(proofs).count == 1)
        #expect(server.sent("/v1/first-start").count == 1 && server.introduced.count == 1)
    }

    @Test func whatWasHandedOverAndCannotBeReadPairsNothing() async throws {
        let server = FirstStartServer(word: word.plain, astray: ["/v1/first-start/proof": [.success(PairingServer.json(["sealed": "AAAA"]))]])
        await #expect(throws: FirstStartFault.noAnswer) { _ = try await way(server).start(at: address, named: nil, word: word) }
    }

    @Test(arguments: [("open", FirstStartState.open), ("closed", .closed), ("owned", .owned)])
    func aServerSaysWhereItStandsWithItsOwner(said: String, state: FirstStartState) async throws {
        #expect(try await way(FirstStartServer(word: word.plain, stands: said)).state(at: address) == state)
    }

    /// One that has no such way, or is asked from outside its home, says
    /// a word of the contract's and nothing of an owner: it is paired by a
    /// code, as ever.
    @Test func aServerThatSaysNothingOfItIsPairedByACode() async throws {
        for answer in [PairingServer.refused, HTTPAnswer(status: 404, body: Data(#"{"error":{"word":"not-found"}}"#.utf8))] {
            let server = FirstStartServer(word: word.plain, astray: ["/v1/first-start": [.success(answer)]])
            #expect(try await way(server).state(at: address) == .owned)
        }
    }

    @Test func whatIsNoAnswerOfAServersIsNoServer() async throws {
        let astray: [Result<HTTPAnswer, HTTPError>] = [.failure(.unreachable("no route")), .success(HTTPAnswer(status: 502)),
                                                       .success(PairingServer.json(["state": "ours"])), .success(HTTPAnswer(status: 200, body: Data("<html>".utf8)))]
        let server = FirstStartServer(word: word.plain, astray: ["/v1/first-start": astray])
        for _ in astray {
            await #expect(throws: JoiningFault.noServer) { _ = try await way(server).state(at: address) }
        }
    }

    /// The page its owner is made at is the server's own first page, the
    /// word with its address: every address of it is one the rule opens.
    @Test func thePagesBeginWhereTheOwnerIsMadeTheWordWithTheAddress() throws {
        let store = UUID(uuidString: "5E1F0000-0000-8000-8000-000000000001")!
        let pages = ServerPages(name: "Ecran", address: URL(string: "https://192.0.2.10:32726/")!, heldTo: [1, 2, 3], store: store)
        let first = way(FirstStartServer(word: word.plain)).page(for: word, of: pages)
        #expect(first.address.absoluteString == "https://192.0.2.10:32726/?word=\(Self.written)")
        #expect(first.name == pages.name && first.heldTo == pages.heldTo && first.store == pages.store)
        // The page is known again where the server sends its form back.
        #expect(first.ownerIsMadeAt == ["/claim"] && pages.ownerIsMadeAt == nil)
        #expect(PagesRule(first).makesTheOwner(at: first.address) && PagesRule(first).makesTheOwner(at: URL(string: "https://192.0.2.10:32726/claim")))
        #expect(!PagesRule(first).makesTheOwner(at: pages.address))
        #expect(PagesRule(first).way(to: first.address) == .here && PagesRule(first).way(to: pages.address) == .here)
        #expect(PagesRule(first).way(to: URL(string: "http://192.0.2.10:32726/?word=\(Self.written)")) == .nowhere)
    }
}
