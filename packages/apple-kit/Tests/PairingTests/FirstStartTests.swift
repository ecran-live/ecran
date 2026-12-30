import CryptoKit
@testable import Pairing
import Testing

/// The device's side of a first start from an app: the contract's own, with
/// nothing left to chance, and what must not make a server anybody's.
@Suite struct FirstStartTests {
    private let whole: WholeFirstStart

    init() throws { whole = try WholeFirstStart.read() }

    private func theAsk() throws -> PairingAsk {
        try PairingAsk(word: whole.word, session: whole.session.bytes, scalar: whole.device.scalar.bytes)
    }

    @Test func theContractsFirstStartIsMadeValueByValue() throws {
        #expect(CPace.firstStartChannel == whole.channel.bytes)
        #expect(PairingAsk.held(of: whole.word) == whole.held.bytes)
        let ask = try theAsk()
        #expect(ask.message == whole.device.message.bytes)
        let session = try ask.hear(message: whole.server.message.bytes, proof: whole.proofs.server.bytes)
        #expect(session.key == whole.key.bytes)
        #expect(session.deviceProof == whole.proofs.device.bytes)

        // What is said inside is sealed as a pairing's is, label for label.
        let byDevice = whole.sealed.by_the_device, byServer = whole.sealed.by_the_server
        #expect(PairingSession.Direction.fromDevice.rawValue == byDevice.label)
        #expect(PairingSession.Direction.fromServer.rawValue == byServer.label)
        #expect(session.sealingKey(.fromDevice) == SymmetricKey(data: byDevice.key.bytes))
        #expect(session.sealingKey(.fromServer) == SymmetricKey(data: byServer.key.bytes))
        #expect(try session.seal(Array(byDevice.plain.utf8)) == byDevice.sealed.bytes)
        #expect(try session.open(byServer.sealed.bytes) == Array(byServer.plain.utf8))
    }

    @Test func aWordIsTheSameHoweverItIsTyped() throws {
        let made = whole.word.filter { $0 != "-" }
        let ways = [made, made.lowercased(), whole.word.lowercased(), whole.word.replacingOccurrences(of: "-", with: " "),
                    " \(whole.word)\t", String(whole.word.enumerated().map { $0.offset.isMultiple(of: 2) ? Character($0.element.lowercased()) : $0.element })]
        for typed in ways {
            #expect(PairingAsk.held(of: typed) == whole.held.bytes)
            #expect(try PairingAsk(word: typed, session: whole.session.bytes, scalar: whole.device.scalar.bytes).message == whole.device.message.bytes)
        }
    }

    @Test func aServerWithTheWordIsProved() throws {
        let ask = try PairingAsk(word: whole.word)
        let server = try ServersSide(word: whole.word, to: ask, scalar: whole.server.scalar.bytes)
        let session = try ask.hear(message: server.message, proof: server.proof)
        #expect(session.deviceProof == server.session.deviceProof)
        #expect(try session.open(server.session.seal([4, 5], .fromServer)) == [4, 5])
    }

    @Test func aServerWithAnotherWordIsNot() throws {
        let ask = try theAsk()
        var other = Array(whole.word)
        other[0] = other[0] == "A" ? "B" : "A"
        let server = try ServersSide(word: String(other), to: ask, scalar: whole.server.scalar.bytes)
        #expect(throws: PairingError.notTheProofDue) { try ask.hear(message: server.message, proof: server.proof) }
    }

    /// The channel is in the generator: an answer made for a pairing, by
    /// whoever holds the very same secret, proves nothing in a first start,
    /// and a first start's nothing in a pairing.
    @Test func whatWasSaidInAPairingProvesNothingHere() throws {
        let ask = try theAsk()
        let held = PairingAsk.held(of: whole.word)
        let message = try CPace.share(secret: held, channel: CPace.channel, sid: ask.session, scalar: whole.server.scalar.bytes)
        let k = try CPace.multiply(whole.server.scalar.bytes, ask.message)
        let pairings = PairingSession(sid: ask.session, k: k, asked: ask.message, answered: message)
        let proof = Array(HMAC<SHA512>.authenticationCode(for: pairings.answered, using: pairings.proofKey))
        #expect(throws: PairingError.notTheProofDue) { try ask.hear(message: message, proof: proof) }
    }

    @Test func everyAskIsOfItsOwn() throws {
        let asks = try (0..<8).map { _ in try PairingAsk(word: whole.word) }
        #expect(Set(asks.map(\.session)).count == 8)
        #expect(Set(asks.map(\.message)).count == 8)
    }

    @Test func printedItSaysNothingOfTheWord() throws {
        let ask = try theAsk()
        #expect("\(ask) \(String(reflecting: ask))" == "a pairing's ask a pairing's ask")
    }
}
