/// The first page of an Apple TV that has no server yet, and the same
/// page when another server is chosen. What only one way of joining a
/// server says, that way brings with its page.
public protocol SetupPhrases: Sendable {
    var connectToYourServer: String { get }
    var connect: String { get }

    // The servers of the home's network, and an address typed.
    var onYourNetwork: String { get }
    var lookingForServers: String { get }
    var noServerFoundYet: String { get }
    var typeAnAddress: String { get }
    /// `who`: a server's name, or the address typed.
    func asking(_ who: String) -> String
    var notAnAddress: String { get }
    func needsHTTPS(_ host: String) -> String
    func noServer(at who: String) -> String
    func speaksAnother(at who: String) -> String
    func notByThatName(_ host: String) -> String

    // The code.
    var pairThisDevice: String { get }
    var onAPhoneOrComputerOpen: String { get }
    var thenTypeThisCode: String { get }
    var ifYouWereInvited: String { get }
    var orPointACamera: String { get }
    var waitingForTheCode: String { get }
    var thatWasAnotherCode: String { get }
    func notAnswering(_ who: String) -> String
    var chooseAnotherServer: String { get }
    /// On a device that has a browser of its own: the button that opens
    /// the server's page there, where the code is typed.
    var openTheServersPage: String { get }
    /// On a device whose browser opens over the app, so that the code is
    /// out of sight where it is typed: the button that copies it, and
    /// what the button says once it has.
    var copyTheCode: String { get }
    var codeCopied: String { get }

    // A server that took this device back.
    func noLongerPaired(with who: String) -> String
    var whyNoLongerPaired: String { get }
    // Another server at its address.
    func anotherAnswers(for who: String) -> String
    var whyAnotherAnswers: String { get }
    // Either way.
    var pairAgain: String { get }
}
