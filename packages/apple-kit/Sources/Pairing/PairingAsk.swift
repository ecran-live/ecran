import CryptoKit

/// The device's side of a pairing, from a code to the server's answer: made
/// once for a code, its message sent as often as the device asks, and one
/// answer heard (docs/spec/pairing.md). A first start from an app is the
/// same ask, made from the server's word on a channel of its own.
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

    /// The device's side of a first start from an app
    /// (docs/spec/first-start.md, "From an app"): the same proof on a
    /// channel of its own, over what the server kept of its word. `word` is
    /// the word as somebody typed it, in either case, with or without its
    /// dashes. It is told to nobody: the message says nothing of it, and a
    /// server that does not hold it gives no proof that is the one due.
    public init(word: String) throws(PairingError) {
        try self.init(word: word, session: Self.random(CPace.sessionBytes))
    }

    /// The same with less left to chance, or nothing: for the contract's
    /// vector.
    init(
        word: String, session: [UInt8], scalar: [UInt8] = Self.random(CPace.scalarBytes)
    ) throws(PairingError) {
        self.session = session
        self.scalar = scalar
        message = try CPace.share(secret: Self.held(of: word), channel: CPace.firstStartChannel, sid: session, scalar: scalar)
    }

    /// What a server keeps of its first start's word, as whoever was typed
    /// the word works it out: SHA-256 over the word as it was made, in
    /// capitals and without the dashes and spaces it is written and typed
    /// with.
    static func held(of word: String) -> [UInt8] {
        let plain = word.utf8.compactMap { byte -> UInt8? in
            switch byte {
            case UInt8(ascii: "-"), UInt8(ascii: " "), UInt8(ascii: "\t"): nil
            case UInt8(ascii: "a")...UInt8(ascii: "z"): byte - 32
            default: byte
            }
        }
        return Array(SHA256.hash(data: plain))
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
