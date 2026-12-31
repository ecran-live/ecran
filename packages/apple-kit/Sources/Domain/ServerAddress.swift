import Foundation

/// Where a server answers: a scheme, a host and a port, and nothing after
/// them. Typed by somebody, or found on the home's network.
public struct ServerAddress: Hashable, Sendable {
    /// The port of a server that says no other.
    public static let usualPort = 32726

    /// Why what was typed is not taken.
    public enum Fault: Error, Equatable, Sendable {
        case notAnAddress
        /// The address is not one of a home's network, and only those are
        /// asked over plain HTTP: the system refuses the others.
        case needsHTTPS(host: String)
    }

    /// `http://192.0.2.10:32726`, with no slash at its end.
    public let text: String
    /// What the screens show: the host, and the port where it is not the
    /// usual one of its scheme.
    public let shown: String

    /// As somebody types it: `http://` is filled in where no scheme is
    /// given, and the usual port where a plain address names none. What
    /// comes after the host and the port is let go.
    public init(typed: String) throws(Fault) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.utf8.count <= 300 else { throw .notAnAddress }
        let whole = trimmed.contains("://") ? trimmed : "http://" + trimmed
        guard let parts = URLComponents(string: whole), let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = parts.host?.lowercased(), Self.isAHost(host), parts.user == nil, parts.password == nil,
              parts.port.map({ (1...65535).contains($0) }) ?? true else { throw .notAnAddress }
        guard scheme == "https" || Self.isAtHome(host) else { throw .needsHTTPS(host: host) }
        let usual = scheme == "http" ? Self.usualPort : 443
        let port = parts.port ?? usual
        shown = port == usual ? host : "\(host):\(port)"
        text = scheme == "https" && port == usual ? "https://\(host)" : "\(scheme)://\(host):\(port)"
    }

    private init(text: String, shown: String) {
        self.text = text
        self.shown = shown
    }

    /// Whether this is an address of the home's, where nobody vouches for a
    /// server: a device that was paired holds it to its key there. Anywhere
    /// else the address is a name with a certificate, which the system
    /// looks at.
    public var isPlain: Bool { text.hasPrefix("http://") }

    /// The same host and port, encrypted.
    public var encrypted: ServerAddress {
        isPlain ? ServerAddress(text: "https://" + text.dropFirst("http://".count), shown: shown) : self
    }

    /// The host as it is asked, an IPv6 address without its brackets, and
    /// the port.
    private var parts: (host: String, port: Int)? {
        guard let parts = URLComponents(string: text), var host = parts.host?.lowercased(), !host.isEmpty else { return nil }
        if host.hasPrefix("["), host.hasSuffix("]") { host = String(host.dropFirst().dropLast()) }
        return (host, parts.port ?? (isPlain ? Self.usualPort : 443))
    }

    /// The same server as a browser on its own machine is given it:
    /// `http://localhost:32726`, the port it answers at. Nil at a name with
    /// a certificate, which is opened as it is from everywhere.
    public var onItsOwnMachine: ServerAddress? {
        guard isPlain, let port = parts?.port else { return nil }
        return ServerAddress(text: "http://localhost:\(port)", shown: port == Self.usualPort ? "localhost" : "localhost:\(port)")
    }

    /// Whether an address of the home's is this very machine's: the
    /// loopback, or an address in numbers that the machine has. A name is
    /// not looked up, and is nobody's.
    public func isOf(thisMachine own: any OwnAddresses) -> Bool {
        guard isPlain, let host = parts?.host else { return false }
        if host == "localhost" || host == "::1" { return true }
        let between = host.split(separator: ".", omittingEmptySubsequences: false)
        if between.count == 4, between.compactMap({ UInt8($0) }).count == 4, between[0] == "127" { return true }
        return own.holds(host)
    }

    /// The address of a path of the contract's: `/v1/server`.
    public func url(_ path: String) -> URL? { URL(string: text + path) }

    /// Letters, digits, dots and dashes; or an IPv6 address in its brackets.
    private static func isAHost(_ host: String) -> Bool {
        if host.hasPrefix("[") { return host.hasSuffix("]") && host.dropFirst().dropLast().allSatisfy { $0.isHexDigit || $0 == ":" || $0 == "." } }
        guard !host.isEmpty, !host.hasPrefix("."), !host.hasPrefix("-") else { return false }
        return host.utf8.allSatisfy { (0x61...0x7a).contains($0) || (0x30...0x39).contains($0) || $0 == 0x2d || $0 == 0x2e }
    }

    /// Whether the system lets the app ask this host over plain HTTP: the
    /// private addresses, this machine, a name with no dot in it, and a
    /// name of `.local`. A VPN's addresses, a public one and a name of the
    /// internet's are refused before anything is sent (run in tvOS's
    /// simulator, with the app's `NSAllowsLocalNetworking`).
    static func isAtHome(_ host: String) -> Bool {
        if host.hasPrefix("[") {
            let address = host.dropFirst().dropLast()
            return address == "::1" || ["fc", "fd", "fe8", "fe9", "fea", "feb"].contains { address.hasPrefix($0) }
        }
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { UInt8($0) }
        if parts.count == 4, numbers.count == 4 {
            switch (numbers[0], numbers[1]) {
            case (10, _), (127, _), (192, 168), (172, 16...31), (169, 254): return true
            default: return false
            }
        }
        return parts.count == 1 && !host.allSatisfy(\.isNumber) || host.hasSuffix(".local")
    }
}
