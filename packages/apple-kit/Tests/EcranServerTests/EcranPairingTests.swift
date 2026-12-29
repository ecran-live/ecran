import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// Joining a server, the device's side: what answers at an address, and a
/// pairing from its first code to what is kept.
@Suite struct EcranPairingTests {
    private let address = try! ServerAddress(typed: "10.0.0.2")

    /// The codes it shows, one after the other.
    private final class Codes: @unchecked Sendable {
        private let lock = NSLock()
        private var left: [String]
        init(_ codes: [String]) { left = codes }
        func next() -> String { lock.withLock { left.count > 1 ? left.removeFirst() : left[0] } }
    }

    private func pairing(_ server: any HTTPExchange, codes: [String] = ["48291357"], log: RecordingLog = RecordingLog(),
                         pause: @escaping @Sendable () async throws -> Void = { try await Task.sleep(for: .milliseconds(1)) }) -> EcranPairing {
        let codes = Codes(codes)
        return EcranPairing(http: server, device: "The television", log: log, pause: pause, code: { codes.next() })
    }

    private func steps(_ pairing: EcranPairing, named name: String? = "Ecran", after: (PairingStep) -> Void = { _ in }) async -> [PairingStep] {
        var all: [PairingStep] = []
        for await step in pairing.pair(at: address, named: name) {
            all.append(step)
            after(step)
            if all.count > 20 { break }
        }
        return all
    }

    private func json(_ data: Data) throws -> NSDictionary {
        let read = try JSONSerialization.jsonObject(with: data) as? NSDictionary
        return try #require(read)
    }

    private func joined(_ steps: [PairingStep]) -> EcranLink? {
        if case .joined(let link)? = steps.last { return EcranLink(link) }
        return nil
    }

    @Test func aCodeTypedAtTheServerPairsTheDevice() async throws {
        let server = PairingServer(typed: "48291357"), log = RecordingLog()
        let all = await steps(pairing(server, log: log))
        #expect(all.first == .code("48291357", afterAnother: false))
        let kept = try #require(joined(all))
        #expect(kept.address == address && kept.name == "Ecran")
        #expect(kept.credential?.text == PairingServer.credential && kept.key.text == PairingServer.key)
        #expect(server.introduced.count == 1 && server.introduced[0].contains("\"The television\"") && server.introduced[0].contains("\"tvos\""))
        // The code goes nowhere: not over the wire, and not into the log.
        for body in server.sent("/v1/pairing") + server.sent("/v1/pairing/proof") { #expect(!String(decoding: body, as: UTF8.self).contains("48291357")) }
        #expect(log.lines.allSatisfy { !$0.contains("4829") && !$0.contains(PairingServer.credential) })
        #expect(server.credentialsSent.isEmpty)
    }

    @Test func whileNobodyTypedItTheSameAskIsSentAgain() async throws {
        let server = PairingServer()
        let turns = Counter()
        let all = await steps(pairing(server, pause: {
            if turns.bump() == 3 { server.type("48291357") }
            try await Task.sleep(for: .milliseconds(1))
        }))
        #expect(joined(all) != nil)
        let asks = server.sent("/v1/pairing")
        #expect(asks.count == 4)
        let same = try asks.map(json)
        #expect(Set(same).count == 1)
        #expect(all.filter { if case .code = $0 { true } else { false } }.count == 1)
    }

    @Test func aServerGivenAnotherCodeSpendsThisOneAndIsToldNothingMore() async throws {
        let server = PairingServer(typed: "11223344")
        let all = await steps(pairing(server, codes: ["48291357", "55667788"])) { step in
            if step == .code("55667788", afterAnother: true) { server.type("55667788") }
        }
        #expect(all.prefix(2) == [.code("48291357", afterAnother: false), .code("55667788", afterAnother: true)])
        #expect(joined(all) != nil)
        // The proof went to the server that held the code, and to no other.
        #expect(server.sent("/v1/pairing/proof").count == 1)
    }

    /// A typed code stands at the server for a minute: a new code asked with
    /// meanwhile would be spent on it, and the next, under the eyes of
    /// whoever is reading it off the screen.
    @Test func aNewCodeIsNotSpentOnWhatWasTypedBeforeIt() async throws {
        let server = PairingServer(typed: "11223344"), turns = Counter()
        let pause: @Sendable () async throws -> Void = {
            if turns.bump() == 12 { server.type("55667788") }
            try await Task.sleep(for: .milliseconds(1))
        }
        let all = await steps(pairing(server, codes: ["48291357", "55667788", "99887766"], pause: pause))
        #expect(joined(all) != nil)
        #expect(all.filter { if case .code = $0 { true } else { false } }.count == 2)
        // One ask for each of the two codes: the first sent on until what
        // it is told changes.
        let asks = try server.sent("/v1/pairing").map(json)
        #expect(Set(asks).count == 2 && asks.count >= 12)
        #expect(asks.last != asks.first && asks.dropLast().allSatisfy { $0 == asks.first })
    }

    /// The minute may also simply pass, with nothing typed.
    @Test func theNewCodeIsAskedWithOnceTheOldOneStandsNoLonger() async throws {
        let server = PairingServer(typed: "11223344"), turns = Counter()
        let pause: @Sendable () async throws -> Void = {
            switch turns.bump() {
            case 5: server.type(nil)
            case 9: server.type("55667788")
            default: break
            }
            try await Task.sleep(for: .milliseconds(1))
        }
        let all = await steps(pairing(server, codes: ["48291357", "55667788", "99887766"], pause: pause))
        #expect(joined(all) != nil)
        #expect(all.filter { if case .code = $0 { true } else { false } }.count == 2)
    }

    @Test func anAnswerLostOnTheWayIsAskedForAgainWithTheSameProof() async throws {
        let server = PairingServer(typed: "48291357", astray: ["/v1/pairing/proof": [.failure(.timedOut(seconds: 8)), .success(HTTPAnswer(status: 502))]])
        let all = await steps(pairing(server))
        #expect(joined(all) != nil)
        #expect(all.contains(.answering(false)) && all.contains(.answering(true)))
        let proofs = try server.sent("/v1/pairing/proof").map(json)
        #expect(proofs.count == 3 && Set(proofs).count == 1)
    }

    @Test func aProofTheServerRefusesSpendsTheCode() async throws {
        let server = PairingServer(typed: "48291357", astray: ["/v1/pairing/proof": [.success(PairingServer.refused)]])
        let all = await steps(pairing(server, codes: ["48291357", "55667788"])) { step in
            if step == .code("55667788", afterAnother: true) { server.type("55667788") }
        }
        #expect(all.contains(.code("55667788", afterAnother: true)))
        #expect(joined(all) != nil)
    }

    @Test func aServerThatStopsAnsweringIsSaidAndTheCodeStands() async throws {
        let server = PairingServer(typed: "48291357", astray: ["/v1/pairing": [.failure(.unreachable("no route")), .failure(.unreachable("no route"))]])
        let all = await steps(pairing(server))
        #expect(all.prefix(3) == [.code("48291357", afterAnother: false), .answering(false), .answering(true)])
        #expect(joined(all) != nil)
    }

    @Test func leavingThePageEndsTheAsking() async throws {
        let server = PairingServer()
        let reading = Task { await steps(pairing(server)) }
        while server.sent("/v1/pairing").count < 2 { try await Task.sleep(for: .milliseconds(1)) }
        reading.cancel()
        _ = await reading.value
        try await Task.sleep(for: .milliseconds(30))
        let asked = server.sent("/v1/pairing").count
        try await Task.sleep(for: .milliseconds(60))
        #expect(server.sent("/v1/pairing").count == asked)
    }

    // MARK: what answers at an address

    private func look(_ answer: StubHTTPExchange.Answer) async throws {
        try await pairing(StubHTTPExchange(["GET http://10.0.0.2:32726/v1/server": [answer]])).look(at: address)
    }

    @Test func aServerIsAskedWhatItIsBeforeItIsTaken() async throws {
        try await look(.status(200, #"{"product":"ecran","version":"1","contract":["v1"]}"#))
        await #expect(throws: JoiningFault.speaksAnother) { try await look(.status(200, #"{"product":"ecran","version":"9","contract":["v2"]}"#)) }
        await #expect(throws: JoiningFault.noServer) { try await look(.status(200, #"{"product":"another","version":"1","contract":["v1"]}"#)) }
        await #expect(throws: JoiningFault.noServer) { try await look(.status(200, "<html>")) }
        await #expect(throws: JoiningFault.noServer) { try await look(.status(301)) }
        await #expect(throws: JoiningFault.noServer) { try await look(.failure(.timedOut(seconds: 8))) }
        await #expect(throws: JoiningFault.notByThatName) { try await look(.status(403, #"{"error":{"word":"refused"}}"#)) }
    }

    // MARK: the code

    @Test func aCodeIsEightDigitsAndNoneSomebodyWouldTry() {
        var chance = SystemRandomNumberGenerator()
        for _ in 0..<2000 {
            let code = PairingCode.make(using: &chance)
            #expect(code.utf8.count == 8 && code.utf8.allSatisfy { (0x30...0x39).contains($0) })
        }
        let twelve = (0...9).map { String(repeating: "\($0)", count: 8) } + ["12345678", "87654321"]
        #expect(twelve.allSatisfy(PairingCode.isOneSomebodyWouldTry))
        #expect(!PairingCode.isOneSomebodyWouldTry("48291357") && !PairingCode.isOneSomebodyWouldTry("00000001"))
    }
}
