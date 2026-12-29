import Domain
import Foundation

/// What is kept of a server this device was paired with: where it answers,
/// what it calls itself, its key, and the device's credential. It travels
/// through the app inside a `ServerLink`, which nothing but this target
/// reads.
struct EcranLink: Codable, Equatable, Sendable {
    let address: ServerAddress
    /// What the server called itself where it was found; nil where its
    /// address was typed.
    let name: String?
    /// The server's public key, as the pairing handed it over: what every
    /// later connection is held to at an address of the home's.
    let key: WireBytes
    /// Nil once the server said that this device is none of its own.
    let credential: Credential?

    enum CodingKeys: CodingKey { case address, name, key, credential }

    init(address: ServerAddress, name: String?, key: WireBytes, credential: Credential?) {
        self.address = address
        self.name = name
        self.key = key
        self.credential = credential
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        address = try ServerAddress(typed: container.decode(String.self, forKey: .address))
        name = try container.decodeIfPresent(String.self, forKey: .name)
        key = try container.decode(WireBytes.self, forKey: .key)
        credential = try container.decodeIfPresent(Credential.self, forKey: .credential)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(address.text, forKey: .address)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encode(key, forKey: .key)
        try container.encodeIfPresent(credential, forKey: .credential)
    }

    /// Nil for what this target did not write.
    init?(kept: String) {
        guard let read = try? JSONDecoder().decode(EcranLink.self, from: Data(kept.utf8)) else { return nil }
        self = read
    }

    init?(_ link: ServerLink) { self.init(kept: link.kept) }

    var serverLink: ServerLink {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let kept = (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        return ServerLink(host: address.shown, kept: kept, isParted: credential == nil)
    }

    /// What is left once the credential opens nothing.
    var parted: EcranLink { EcranLink(address: address, name: name, key: key, credential: nil) }
}

/// Which server a link is of, for the page that joins it again.
public struct JoinedServer: Equatable, Sendable {
    public let address: ServerAddress
    public let name: String?

    public init?(_ link: ServerLink) {
        guard let kept = EcranLink(link) else { return nil }
        address = kept.address
        name = kept.name
    }
}
