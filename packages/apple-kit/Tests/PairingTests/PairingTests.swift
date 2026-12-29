import CryptoKit
@testable import Pairing
import Testing

/// The device's side of a whole pairing: the contract's own, with nothing
/// left to chance, and what must not pair.
@Suite struct PairingTests {
    private let whole: WholePairing

    init() throws { whole = try WholePairing.read() }

    private func theAsk() throws -> PairingAsk {
        try PairingAsk(code: whole.code, session: whole.session.bytes, scalar: whole.device.scalar.bytes)
    }

    private func theSession() throws -> PairingSession {
        try theAsk().hear(message: whole.server.message.bytes, proof: whole.proofs.server.bytes)
    }

    @Test func theContractsPairingIsMadeValueByValue() throws {
        #expect(CPace.channel == whole.channel.bytes)
        #expect(try theAsk().message == whole.device.message.bytes)
        let session = try theSession()
        #expect(session.key == whole.key.bytes)
        #expect(session.deviceProof == whole.proofs.device.bytes)

        let byDevice = whole.sealed.by_the_device, byServer = whole.sealed.by_the_server
        #expect(PairingSession.Direction.fromDevice.rawValue == byDevice.label)
        #expect(PairingSession.Direction.fromServer.rawValue == byServer.label)
        #expect(session.sealingKey(.fromDevice) == SymmetricKey(data: byDevice.key.bytes))
        #expect(session.sealingKey(.fromServer) == SymmetricKey(data: byServer.key.bytes))
        #expect(try session.seal(Array(byDevice.plain.utf8)) == byDevice.sealed.bytes)
        #expect(try session.open(byServer.sealed.bytes) == Array(byServer.plain.utf8))
    }

    @Test func aServerWithTheCodeIsPairedWith() throws {
        let ask = try PairingAsk(code: "48291357")
        let server = try ServersSide(code: "48291357", to: ask, scalar: whole.server.scalar.bytes)
        let session = try ask.hear(message: server.message, proof: server.proof)
        #expect(session.deviceProof == server.session.deviceProof)
        #expect(try server.session.open(session.seal([1, 2, 3]), .fromDevice) == [1, 2, 3])
        #expect(try session.open(server.session.seal([4, 5], .fromServer)) == [4, 5])
    }

    @Test func aServerWithAnotherCodeIsNot() throws {
        let ask = try theAsk()
        let server = try ServersSide(code: "48291358", to: ask, scalar: whole.server.scalar.bytes)
        #expect(throws: PairingError.notTheProofDue) { try ask.hear(message: server.message, proof: server.proof) }
    }

    @Test func aProofThatIsNotTheOneDueGivesNoSession() throws {
        let ask = try theAsk()
        let due = whole.proofs.server.bytes
        var changed = due
        changed[63] ^= 1
        // The device's own proof, sent back to it, is none of the server's.
        for proof in [changed, whole.proofs.device.bytes, Array(due.dropLast()), due + [0], []] {
            #expect(throws: PairingError.notTheProofDue) {
                try ask.hear(message: whole.server.message.bytes, proof: proof)
            }
        }
    }

    @Test func whatIsNoMessageIsRefused() throws {
        let ask = try theAsk()
        let message = whole.server.message.bytes
        for answer in [[], Array(message.dropLast()), message + [0]] {
            #expect(throws: PairingError.notAMessage) {
                try ask.hear(message: answer, proof: whole.proofs.server.bytes)
            }
        }
        #expect(throws: PairingError.notAMessage) {
            try PairingAsk(code: whole.code, session: [1, 2, 3], scalar: whole.device.scalar.bytes)
        }
    }

    @Test func whatWasChangedOnTheWayOpensToNothing() throws {
        let session = try theSession()
        let sealed = whole.sealed.by_the_server.sealed.bytes
        for at in [0, sealed.count / 2, sealed.count - 1] {
            var changed = sealed
            changed[at] ^= 1
            #expect(throws: PairingError.notSealedHere) { try session.open(changed) }
        }
        for short in [[], Array(sealed.prefix(15)), Array(sealed.dropLast())] {
            #expect(throws: PairingError.notSealedHere) { try session.open(short) }
        }
        // What the device sealed itself, sent back to it.
        #expect(throws: PairingError.notSealedHere) { try session.open(whole.sealed.by_the_device.sealed.bytes) }
    }

    @Test func everyAskIsOfItsOwn() throws {
        let asks = try (0..<8).map { _ in try PairingAsk(code: "48291357") }
        #expect(Set(asks.map(\.session)).count == 8)
        #expect(Set(asks.map(\.message)).count == 8)
        #expect(asks.allSatisfy { $0.session.count == 16 && $0.message.count == 32 })
        // And not by the session alone: the scalar is another each time.
        let again = try (0..<8).map { _ in try PairingAsk(code: "48291357", session: whole.session.bytes) }
        #expect(Set(again.map(\.message)).count == 8)
    }

    @Test func printedNeitherSaysWhatItHolds() throws {
        let ask = try theAsk(), session = try theSession()
        #expect("\(ask) \(String(reflecting: ask))" == "a pairing's ask a pairing's ask")
        #expect("\(session) \(String(reflecting: session))" == "a pairing's session a pairing's session")
    }
}
