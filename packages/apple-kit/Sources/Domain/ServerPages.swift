import Foundation

/// A server's own pages, which its owner manages it by, as an app that can
/// show a page is handed them: where the first one is, the key whoever
/// answers there is held to, and the name of the store that what the pages
/// keep on this device (the owner's sign-in) is kept in.
///
/// The pages are the server's, drawn by it, and the same on every device:
/// an app shows them and reads nothing in them. It never keeps the owner's
/// password, which is typed into the server's own page.
public struct ServerPages: Equatable, Sendable {
    /// What the server is called over its pages: the name it gave itself
    /// where it was found, or the address it was typed by.
    public let name: String
    /// The first page: `https://` and the server's address, always. It is
    /// the page the server opens with, or, where a server with no owner
    /// was just paired with, the one its owner is made at
    /// (`FirstStarting.page(for:of:)`).
    public let address: URL
    /// The server's public key, as the pairing handed it over: at an
    /// address of the home's, whoever answers has to show it before
    /// anything is sent. Nil at a name with a certificate, which the
    /// system looks at.
    public let heldTo: [UInt8]?
    /// A store for each server, named by what tells one server from
    /// another: a cookie is kept by a host without its port, so that in
    /// one store for all, the sign-in of one server would be sent to the
    /// next one paired at the same address.
    public let store: UUID
    /// Where the page that shows is the one the server's owner is made
    /// at, the first page's own address aside: the paths at which the
    /// server answers that page's form when it sends it back. Nil where
    /// the first page is any other.
    public let ownerIsMadeAt: [String]?

    public init(name: String, address: URL, heldTo: [UInt8]?, store: UUID, ownerIsMadeAt: [String]? = nil) {
        self.name = name
        self.address = address
        self.heldTo = heldTo
        self.store = store
        self.ownerIsMadeAt = ownerIsMadeAt
    }
}

/// What a server's pages are held to, where an app shows them: who may
/// answer, and which addresses may be opened. Everything a page, a link or
/// an answer asks for is put to it, and nothing is opened that it did not
/// take.
public struct PagesRule: Equatable, Sendable {
    /// Where an address a page asks for is opened.
    public enum Way: Equatable, Sendable {
        /// It is one of the server's own, encrypted: it is opened where
        /// the pages are.
        case here
        /// It is somebody else's, encrypted: it is no page of the server's,
        /// and is opened by the system's own browser, when somebody
        /// pressed for it and never by itself.
        case outside
        /// It is opened nowhere: plain HTTP, the server's own too, and
        /// everything that is no page.
        case nowhere
    }

    /// Who answers at the pages' address.
    public enum Answerer: Equatable, Sendable {
        /// It shows the key the pages are held to.
        case theServer
        /// It shows another: nothing is sent to it.
        case another
        /// The pages are held to no key: the system judges the
        /// certificate, as it does a name's.
        case theSystems
    }

    public let pages: ServerPages

    public init(_ pages: ServerPages) {
        self.pages = pages
    }

    public func way(to asked: URL?) -> Way {
        guard let asked, asked.scheme?.lowercased() == "https", let host = asked.host?.lowercased(), !host.isEmpty,
              asked.user == nil, asked.password == nil else { return .nowhere }
        guard pages.address.scheme?.lowercased() == "https", host == pages.address.host?.lowercased(),
              (asked.port ?? 443) == (pages.address.port ?? 443) else { return .outside }
        return .here
    }

    /// `shows`: whether whoever answers shows this key, asked only where
    /// the pages are held to one.
    public func answerer(shows: (_ key: [UInt8]) -> Bool) -> Answerer {
        guard let key = pages.heldTo else { return .theSystems }
        return shows(key) ? .theServer : .another
    }

    /// Whether the page at an address is the one the server's owner is
    /// made at: the first page as it was handed over, or that page sent
    /// back by the server. It is told by the address alone, since nothing
    /// in a page is read; false for every page where the first is any
    /// other.
    public func makesTheOwner(at shown: URL?) -> Bool {
        guard let paths = pages.ownerIsMadeAt, let shown, way(to: shown) == .here else { return false }
        if shown.path == pages.address.path, shown.query == pages.address.query { return true }
        return shown.query == nil && paths.contains(shown.path)
    }

    /// Of the stores this device keeps, those that are no longer a server's
    /// it is paired with: each is taken away whole, so that a server that
    /// was forgotten leaves no sign-in behind.
    public static func left(of kept: [UUID], besides current: UUID?) -> [UUID] {
        kept.filter { $0 != current }
    }
}
