import Foundation

/// The server the app is joined to, as the app holds it: its name to
/// show, and what the ways that joined it keep of it, which nothing else
/// reads. Whoever joins a server makes one (`ServerWays` are asked on
/// it); printing it prints the name.
public struct ServerLink: Hashable, Sendable {
    /// The server's host, with its port where it has one: what the
    /// screens show and the log says.
    public let host: String
    /// What the ways that joined the server read back to speak to it.
    /// It may hold a credential: never shown, never logged.
    public let kept: String
    /// The server no longer takes this device: what opened it is gone, and
    /// what is left is enough to show which server it was and to join it
    /// again. Nothing is asked of a server on such a link.
    public let isParted: Bool

    public init(host: String, kept: String, isParted: Bool = false) {
        self.host = host
        self.kept = kept
        self.isParted = isParted
    }
}

extension ServerLink: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String { "server \(host)" }
    public var debugDescription: String { description }
}
