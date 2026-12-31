import Foundation

/// The addresses this machine has on its networks, as its own system says
/// them. Nobody on a network is asked.
public protocol OwnAddresses: Sendable {
    /// Whether an address in numbers (`192.0.2.10`, `fd00::1`) is one this
    /// machine has now. What is no address in numbers is none of them.
    func holds(_ numbers: String) -> Bool
}

/// Where a pairing's code is typed, as the page that shows the code says
/// it: at the server's own pages, which a browser is shown only where
/// nothing crosses a network unencrypted.
///
/// **At a name with a certificate** the server's page opens in any browser:
/// the page names the address, and has a way there for this device's
/// browser and for a phone's camera. **At an address of the home's** a
/// browser on another machine than the server's own is shown no page: the
/// page with the code names the two ways that open them (an Ecran that is
/// paired already, and a browser on the server's own machine), and nothing
/// on it leads a browser anywhere else. A device that is not paired holds
/// no key of the server's, so it shows none of the server's pages itself.
public struct CodePlace: Equatable, Sendable {
    /// At a name with a certificate: the address a browser opens, in
    /// words. Nil at an address of the home's.
    public let opens: String?
    /// At an address of the home's: what a browser on the server's own
    /// machine opens, in words (`http://localhost:32726`). Nil at a name.
    public let onItsMachine: String?
    /// The page where the code is typed, for a browser on this device: at
    /// a name, or on the server's own machine. Nil where a browser here
    /// would be shown no page.
    public let opensHere: URL?
    /// The same page for a phone's camera: at a name alone, since no
    /// other device's browser is shown a page at an address of the home's.
    public let picture: URL?

    private static let page = "/devices/pair"

    /// `own`: this machine's own addresses, handed only where a server can
    /// run on the device the app is on. Without them no address of the
    /// home's is taken to be this machine's.
    public init(of server: ServerAddress, own: (any OwnAddresses)? = nil) {
        guard server.isPlain else {
            opens = server.text
            onItsMachine = nil
            opensHere = server.url(Self.page)
            picture = opensHere
            return
        }
        let local = server.onItsOwnMachine
        opens = nil
        onItsMachine = local?.text
        opensHere = own.flatMap { server.isOf(thisMachine: $0) ? local?.url(Self.page) : nil }
        picture = nil
    }
}
