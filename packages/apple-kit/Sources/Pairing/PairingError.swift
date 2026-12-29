/// Why a pairing ends. Each ends the try it happened in: the code is not
/// used again.
public enum PairingError: Error, Equatable {
    /// What the server sent is no message of a pairing's. A point of low
    /// order is one: it would give the same key whatever the code.
    case notAMessage
    /// The proof is not the one due: whoever answered does not hold the
    /// code.
    case notTheProofDue
    /// What was sent sealed was not sealed with this session's key.
    case notSealedHere
}
