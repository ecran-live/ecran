/// A server that says on the home's network that it is there.
public struct FoundServer: Identifiable, Hashable, Sendable {
    /// What it calls itself. It proves nothing: whoever is on the network
    /// may say any name. The pairing proves the server.
    public let name: String
    /// Nil while it is not known, or where nothing answers at what the
    /// server said: one that lost its power may stay in the list a while.
    public let address: ServerAddress?

    public init(name: String, address: ServerAddress?) {
        self.name = name
        self.address = address
    }

    /// The network holds each name once.
    public var id: String { name }
}

/// Where the servers on the home's network are found.
public protocol ServerFinding: Sendable {
    /// The whole list each time it changes, for as long as it is read. A
    /// network that cannot be looked through gives an empty list.
    func servers() -> AsyncStream<[FoundServer]>
}

/// Why a server cannot be joined at an address.
public enum JoiningFault: Error, Equatable, Sendable {
    /// Nothing answers there, or something that is no Ecran server.
    case noServer
    /// A server that speaks no contract this app speaks.
    case speaksAnother
    /// A server that does not go by that name: one is asked by its address
    /// in numbers unless its operator named it otherwise.
    case notByThatName
}

/// What a pairing has to say while it goes on.
public enum PairingStep: Equatable, Sendable {
    /// The code to show: eight digits. `afterAnother`: the one before it
    /// was spent on a server that was given another code.
    case code(String, afterAnother: Bool)
    /// The server did not answer, or does again. The code stands.
    case answering(Bool)
    /// The device is paired, and this is what is kept of the server.
    case joined(ServerLink)
}

/// How a server is joined by a code shown here and typed at the server's
/// own page.
public protocol ServerPairing: Sendable {
    /// Whether a server this app can speak to answers there. It throws a
    /// `JoiningFault`, or `CancellationError`.
    func look(at address: ServerAddress) async throws
    /// Shows codes and asks until the device is paired, or until nobody
    /// reads the steps any longer. `name`: what the server calls itself,
    /// where it was found by it.
    func pair(at address: ServerAddress, named name: String?) -> AsyncStream<PairingStep>
}
