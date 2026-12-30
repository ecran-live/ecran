import CryptoKit
@testable import Pairing

/// The server's side of a pairing, for the tests alone: the app holds none
/// of it. The real one is `apps/server/core/internal/cpace`.
struct ServersSide {
    let message: [UInt8]
    let session: PairingSession

    /// Answers with the code the owner typed.
    init(code: String, to ask: PairingAsk, scalar: [UInt8]) throws {
        message = try CPace.share(code: code, sid: ask.session, scalar: scalar)
        let k = try CPace.multiply(scalar, ask.message)
        session = PairingSession(sid: ask.session, k: k, asked: ask.message, answered: message)
    }

    /// Answers a first start with what it kept of its word.
    init(word: String, to ask: PairingAsk, scalar: [UInt8]) throws {
        message = try CPace.share(secret: PairingAsk.held(of: word), channel: CPace.firstStartChannel, sid: ask.session, scalar: scalar)
        let k = try CPace.multiply(scalar, ask.message)
        session = PairingSession(sid: ask.session, k: k, asked: ask.message, answered: message)
    }

    var proof: [UInt8] {
        Array(HMAC<SHA512>.authenticationCode(for: session.answered, using: session.proofKey))
    }
}
