import CryptoKit

/// CPace on X25519 with SHA-512 (draft-irtf-cfrg-cpace, the suite
/// CPACE-X25519-SHA512): what both sides of a pairing work out, under the
/// device's side of it (`PairingAsk`, `PairingSession`).
enum CPace {
    /// The suite's name, in everything that is hashed.
    static let dsi = Array("CPace255".utf8)
    /// What a pairing of Ecran's is, said the same by both sides. It goes
    /// into the generator, so a message made for anything else proves
    /// nothing here.
    static let channel = Array("ecran pairing 1: a device asks, a server answers".utf8)
    /// What a first start from an app is: a channel of its own, so that
    /// nothing said in a pairing proves anything in a first start, or the
    /// other way round.
    static let firstStartChannel = Array("ecran first start 1: a device asks, a server answers".utf8)

    static let sessionBytes = 16
    static let messageBytes = 32
    static let scalarBytes = 32

    /// The point both sides start from: the code, the channel and the
    /// session hashed, and the hash mapped onto the curve.
    static func generator(prs: [UInt8], ci: [UInt8], sid: [UInt8]) -> [UInt8] {
        let string = Strings.generator(dsi: dsi, prs: prs, ci: ci, sid: sid, blockBytes: SHA512.blockByteCount)
        return elligator2(Array(SHA512.hash(data: string).prefix(32)))
    }

    /// A side's message in a pairing: its scalar times the generator.
    static func share(code: String, sid: [UInt8], scalar: [UInt8]) throws(PairingError) -> [UInt8] {
        try share(secret: Array(code.utf8), channel: channel, sid: sid, scalar: scalar)
    }

    /// A side's message: its scalar times the generator that the secret
    /// the two share makes on that channel.
    static func share(secret: [UInt8], channel: [UInt8], sid: [UInt8], scalar: [UInt8]) throws(PairingError) -> [UInt8] {
        guard sid.count == sessionBytes else { throw .notAMessage }
        return try multiply(scalar, generator(prs: secret, ci: channel, sid: sid))
    }

    /// A scalar times a point, as X25519 does it: the scalar is made a
    /// multiple of the curve's cofactor. A point of low order, which would
    /// give the same result whatever the scalar, CryptoKit refuses.
    static func multiply(_ scalar: [UInt8], _ point: [UInt8]) throws(PairingError) -> [UInt8] {
        do {
            let mine = try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: scalar)
            let theirs = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: point)
            return try mine.sharedSecretFromKeyAgreement(with: theirs).withUnsafeBytes { Array($0) }
        } catch {
            throw .notAMessage
        }
    }

    /// The draft's ISK: the shared point, never used or shown by itself,
    /// hashed with the session and with both messages as they were seen.
    static func intermediateKey(
        sid: [UInt8], k: [UInt8], ya: [UInt8], ada: [UInt8], yb: [UInt8], adb: [UInt8]
    ) -> [UInt8] {
        let start = Strings.lvCat([dsi + Array("_ISK".utf8), sid, k])
        return Array(SHA512.hash(data: start + Strings.transcript(ya: ya, ada: ada, yb: yb, adb: adb)))
    }
}
