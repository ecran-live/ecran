/// The device's side of a pairing, from a code to the server's answer: made
/// once for a code, its message sent as often as the device asks, and one
/// answer heard (docs/spec/pairing.md).
public struct PairingAsk: Sendable {
    /// The session's id: random, sent in the clear with the message.
    public let session: [UInt8]
    /// What the device sends. It tells the code to nobody.
    public let message: [UInt8]
    private let scalar: [UInt8]

    /// `code` is the eight digits alone, without the space they are shown
    /// with.
    public init(code: String) throws(PairingError) {
        try self.init(code: code, session: Self.random(CPace.sessionBytes))
    }

    /// The same with less left to chance, or nothing: for the contract's
    /// vectors.
    init(
        code: String, session: [UInt8], scalar: [UInt8] = Self.random(CPace.scalarBytes)
    ) throws(PairingError) {
        self.session = session
        self.scalar = scalar
        message = try CPace.share(code: code, sid: session, scalar: scalar)
    }

    /// The server's message and its proof, as they came: the session the
    /// two share, if the server was given this code, and an error if it was
    /// not. There is no session without the proof.
    public func hear(message answer: [UInt8], proof: [UInt8]) throws(PairingError) -> PairingSession {
        let k = try CPace.multiply(scalar, answer)
        let session = PairingSession(sid: session, k: k, asked: message, answered: answer)
        guard session.isServerProof(proof) else { throw .notTheProofDue }
        return session
    }

    /// The system's own generator, which is made for keys.
    private static func random(_ count: Int) -> [UInt8] {
        var generator = SystemRandomNumberGenerator()
        return (0..<count).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
    }
}

/// Printed, it says what it is and nothing it holds.
extension PairingAsk: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String { "a pairing's ask" }
    public var debugDescription: String { description }
}
