import Domain
import Foundation

// The contract's kinds, as this app reads and writes them
// (`packages/contract/schemas`). Nothing outside this target sees them. A
// member that is not known is passed over: within a version the contract
// grows. What is known is held to what the schema says of it, and an answer
// that is not so is none.

/// Something in an answer is not as its schema says.
private func refuse(_ what: String, at path: [any CodingKey]) -> DecodingError {
    .dataCorrupted(.init(codingPath: path, debugDescription: what))
}

/// `server`: what answers at an address, and which contracts it speaks.
struct ServerInfo: Decodable {
    let contracts: [String]

    enum CodingKeys: String, CodingKey { case product, contract }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        contracts = try container.decode([String].self, forKey: .contract)
        guard try container.decode(String.self, forKey: .product) == "ecran", !contracts.isEmpty,
              contracts.allSatisfy({ $0.hasPrefix("v") && Int($0.dropFirst()).map { $0 > 0 } ?? false }) else {
            throw refuse("no Ecran server", at: container.codingPath)
        }
    }

    /// The one version this app speaks.
    var speaksOurs: Bool { contracts.contains("v1") }
}

/// `failure`: a word, for the app to have words of its own for.
struct FailureWord: Decodable {
    let word: String

    enum CodingKeys: CodingKey { case error }
    enum ErrorKeys: CodingKey { case word }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self).nestedContainer(keyedBy: ErrorKeys.self, forKey: .error)
        word = try container.decode(String.self, forKey: .word)
        let parts = word.split(separator: "-", omittingEmptySubsequences: false)
        guard word.utf8.count <= 64, parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (0x61...0x7a).contains($0) } }) else {
            throw refuse("no word", at: container.codingPath)
        }
    }
}

/// `pairing-ask`.
struct PairingAskSent: Encodable {
    let session: WireBytes
    let message: WireBytes
}

/// `first-start`: where a server stands with its owner.
struct FirstStartStands: Decodable {
    let state: FirstStartState

    enum CodingKeys: CodingKey { case state }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .state) {
        case "open": state = .open
        case "closed": state = .closed
        case "owned": state = .owned
        default: throw refuse("no state of a first start", at: container.codingPath)
        }
    }
}

/// `pairing-answer`.
enum PairingAnswer: Decodable, Equatable {
    case waiting
    case answered(message: [UInt8], proof: [UInt8])

    enum CodingKeys: CodingKey { case state, message, proof }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .state) {
        case "waiting":
            guard !container.contains(.message), !container.contains(.proof) else { throw refuse("waiting, with an answer", at: container.codingPath) }
            self = .waiting
        case "answered":
            let message = try container.decode(WireBytes.self, forKey: .message).bytes
            let proof = try container.decode(WireBytes.self, forKey: .proof).bytes
            guard message.count == 32, proof.count == 64 else { throw refuse("a message or a proof cut short", at: container.codingPath) }
            self = .answered(message: message, proof: proof)
        default:
            throw refuse("a state that is not known", at: container.codingPath)
        }
    }
}

/// `pairing-proof`.
struct PairingProofSent: Encodable {
    let session: WireBytes
    let proof: WireBytes
    let sealed: WireBytes
}

/// `pairing-done`.
struct PairingDone: Decodable {
    let sealed: WireBytes
}

/// `introduction`: what the device says of itself, sealed.
struct Introduction: Encodable {
    let name: String
    let platform = "tvos"

    enum CodingKeys: CodingKey { case name, platform }

    /// One line of at most 64 characters that shows: whatever the device
    /// is called, the server takes it.
    init(name: String) {
        let line = String(String.UnicodeScalarView(name.unicodeScalars.filter {
            switch $0.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator, .privateUse, .surrogate, .unassigned: return false
            default: return true
            }
        })).trimmingCharacters(in: .whitespaces)
        let cut = String(String.UnicodeScalarView(line.unicodeScalars.prefix(64)))
        self.name = cut.isEmpty ? "Apple TV" : cut
    }
}

/// `handover`: the server's key and the device's credential, sealed.
struct Handover: Decodable {
    let key: WireBytes
    let credential: Credential

    enum CodingKeys: CodingKey { case server, credential }
    enum ServerKeys: CodingKey { case key }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.nestedContainer(keyedBy: ServerKeys.self, forKey: .server).decode(WireBytes.self, forKey: .key)
        credential = try container.decode(Credential.self, forKey: .credential)
        guard (32...1024).contains(key.text.utf8.count) else { throw refuse("no key", at: container.codingPath) }
    }
}

/// What opens the server to this device: `<id>.<secret>`. It goes in one
/// header and nowhere else, and printing it prints nothing of it.
struct Credential: Codable, Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    let text: String

    init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, parts[0].utf8.count == 22, parts[1].utf8.count == 43, parts.allSatisfy(\.isInTheWiresAlphabet) else { return nil }
        self.text = text
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let read = Credential(try container.decode(String.self)) else { throw refuse("no credential", at: container.codingPath) }
        self = read
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }

    var header: String { "Bearer \(text)" }
    var description: String { "a credential" }
    var debugDescription: String { description }
}
