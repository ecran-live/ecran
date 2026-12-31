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
    /// At an address of the home's, where a browser on another machine is
    /// shown no page of the server's: where on the server's pages the code
    /// is typed, and the two ways those pages open. The second is followed
    /// by the address a browser on the server's own machine opens.
    var typeThisCodeAtThePages: String { get }
    var thePagesOpenInEcran: String { get }
    var orOnTheServersOwnMachine: String { get }
    var ifYouWereInvited: String { get }
    var orPointACamera: String { get }
    var waitingForTheCode: String { get }
    var thatWasAnotherCode: String { get }
    func notAnswering(_ who: String) -> String
    var chooseAnotherServer: String { get }
    /// On a device whose own browser is shown the server's page: the
    /// button that opens it there, where the code is typed.
    var openTheServersPage: String { get }
    /// On a device whose browser opens over the app, so that the code is
    /// out of sight where it is typed: the button that copies it, and
    /// what the button says once it has.
    var copyTheCode: String { get }
    var codeCopied: String { get }

    // A server with no owner yet: its word, typed here.
    var makeThisServerYours: String { get }
    var typeTheServersWord: String { get }
    /// What the field is called.
    var theServersWord: String { get }
    var continueWithTheWord: String { get }
    /// A wrong word, and something that answered in the server's place:
    /// the two cannot be told apart.
    var notTheServersWord: String { get }
    var takesNoWordNow: String { get }
    func didNotAnswer(_ who: String) -> String
    /// Said over the server's own page where its owner's password is
    /// chosen: how a password manager is reached there, on this device.
    /// Nil on a device that shows no page.
    var passwordManagersWay: String? { get }
    // The same server, on an Apple TV, which shows no page to make it
    // somebody's at: no other device's app says these.
    var noOwnerYet: String { get }
    var makeItYoursElsewhere: String { get }

    // A server that took this device back.
    func noLongerPaired(with who: String) -> String
    var whyNoLongerPaired: String { get }
    // Another server at its address.
    func anotherAnswers(for who: String) -> String
    var whyAnotherAnswers: String { get }
    // Either way.
    var pairAgain: String { get }
}
