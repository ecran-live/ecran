import CryptoKit
import Foundation

/// What the device and the server share once each has the other's message:
/// a key, the same on both sides if, and only if, they started from the same
/// code. `PairingAsk.hear` gives one only once the server showed it holds
/// the key.
public struct PairingSession: Sendable {
    private let sid: [UInt8]
    /// The draft's ISK. Nothing is sealed or proved with it itself: each
    /// use has a key made from it.
    let key: [UInt8]
    let asked: [UInt8]
    let answered: [UInt8]

    init(sid: [UInt8], k: [UInt8], asked: [UInt8], answered: [UInt8]) {
        self.sid = sid
        key = CPace.intermediateKey(sid: sid, k: k, ya: asked, ada: [], yb: answered, adb: [])
        self.asked = Strings.lvCat([asked, []])
        self.answered = Strings.lvCat([answered, []])
    }

    // MARK: The proofs, the draft's key confirmation (its section 10.4)

    /// What the device sends to show it holds the key.
    public var deviceProof: [UInt8] { Array(HMAC<SHA512>.authenticationCode(for: asked, using: proofKey)) }

    /// Whether a proof is the server's, in the same time wherever it
    /// differs from the one due.
    func isServerProof(_ proof: [UInt8]) -> Bool {
        HMAC<SHA512>.isValidAuthenticationCode(proof, authenticating: answered, using: proofKey)
    }

    var proofKey: SymmetricKey {
        SymmetricKey(data: SHA512.hash(data: Array("CPaceMac".utf8) + sid + key))
    }

    // MARK: What is said inside the session

    /// The two things said, each sealed under a key of its own. A key seals
    /// one message and no other, which is why the seal's counter can stand
    /// at nothing.
    enum Direction: String {
        case fromDevice = "ecran pairing 1: the device, sealed"
        case fromServer = "ecran pairing 1: the server, sealed"
    }

    /// Seals what the device says of itself. Once a session: the one
    /// message this key is for.
    public func seal(_ plain: [UInt8]) throws -> [UInt8] { try seal(plain, .fromDevice) }

    /// Opens what the server handed over.
    public func open(_ sealed: [UInt8]) throws(PairingError) -> [UInt8] { try open(sealed, .fromServer) }

    func sealingKey(_ direction: Direction) -> SymmetricKey {
        HKDF<SHA512>.deriveKey(inputKeyMaterial: SymmetricKey(data: key), salt: sid,
                               info: Array(direction.rawValue.utf8), outputByteCount: 32)
    }

    func seal(_ plain: [UInt8], _ direction: Direction) throws -> [UInt8] {
        let box = try ChaChaPoly.seal(plain, using: sealingKey(direction), nonce: ChaChaPoly.Nonce(data: Self.nothing))
        return Array(box.ciphertext + box.tag)
    }

    func open(_ sealed: [UInt8], _ direction: Direction) throws(PairingError) -> [UInt8] {
        do {
            // The counter, what is sealed, its tag: CryptoKit's own order.
            let box = try ChaChaPoly.SealedBox(combined: Self.nothing + sealed)
            return Array(try ChaChaPoly.open(box, using: sealingKey(direction)))
        } catch {
            throw .notSealedHere
        }
    }

    private static let nothing = [UInt8](repeating: 0, count: 12)
}

/// Printed, it says what it is and nothing it holds.
extension PairingSession: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String { "a pairing's session" }
    public var debugDescription: String { description }
}
