struct EnglishSetup: SetupPhrases {
    let device: EnglishDevice

    let connectToYourServer = "Connect to your server"
    let connect = "Connect"

    let onYourNetwork = "On your network"
    let lookingForServers = "Looking for servers…"
    var noServerFoundYet: String { "No server found yet. It has to be running, and on the same network as \(device.this)." }
    let typeAnAddress = "Type an address"
    func asking(_ who: String) -> String { "Asking \(who)…" }
    let notAnAddress = "That is not an address. One is four numbers with dots between them, as the server's own page is opened with."
    func needsHTTPS(_ host: String) -> String { "\(host) is not on your home network. An address outside it has to begin with https://" }
    func noServer(at who: String) -> String { "No Ecran server answers at \(who)." }
    func speaksAnother(at who: String) -> String { "The server at \(who) is of another version than this app understands. Update the one that is older." }
    func notByThatName(_ host: String) -> String { "The server does not answer to the name \(host). Type its address in numbers." }

    var pairThisDevice: String { "Pair \(device.this)" }
    /// On an iPhone or an iPad the page is opened on the device itself.
    var onAPhoneOrComputerOpen: String { device.kind.isTouched ? "In a browser, open" : "On a phone or computer, open" }
    let thenTypeThisCode = "Sign in, choose Devices, then Pair a device, and type this code"
    let typeThisCodeAtThePages = "Type this code at the server's pages, under Devices, then Pair a device"
    let thePagesOpenInEcran = "The server's pages open in Ecran on a Mac, an iPhone or an iPad of the home: in its settings, “Manage this server…”"
    let orOnTheServersOwnMachine = "Or in a browser on the server's own machine, at"
    let ifYouWereInvited = "Invited by somebody? Type it on the page your link opened."
    let orPointACamera = "Or point a phone's camera here"
    let waitingForTheCode = "Waiting for the code to be typed"
    let thatWasAnotherCode = "The server was given another code. Here is a new one."
    func notAnswering(_ who: String) -> String { "\(who) is not answering. This page keeps asking." }
    let chooseAnotherServer = "Choose another server"
    let openTheServersPage = "Open the server's page"
    let copyTheCode = "Copy the code"
    let codeCopied = "Copied"

    let makeThisServerYours = "Make this server yours"
    let typeTheServersWord = "This server has no owner yet. Type the word it said when it started: eight groups of four letters and digits, at the end of its install or in its log."
    let theServersWord = "The server's word"
    let continueWithTheWord = "Continue"
    let notTheServersWord = "That is not this server's word, or something else answered in its place. Nothing more was sent."
    let takesNoWordNow = "This server takes no word now. Start it again for a new one."
    func didNotAnswer(_ who: String) -> String { "\(who) did not answer. Try again." }
    /// Nothing offers a password by itself in a page an app shows: on a
    /// Mac one is made in the manager and pasted, on an iPhone or an iPad
    /// the manager is behind the keyboard's own key.
    var passwordManagersWay: String? {
        switch device.kind {
        case .mac: "Make a password in your password manager and paste it into both fields. Nothing offers one in this window."
        case .iPhone, .iPad: "Your password manager is behind the key over the keyboard."
        case .appleTV: nil
        }
    }
    let noOwnerYet = "This server has no owner yet"
    /// The Apple TV's own, which shows no page: said of it in so many words.
    let makeItYoursElsewhere = "Make it yours from Ecran on a Mac, an iPhone or an iPad, or in a browser on the server's own machine. This Apple TV then shows its code."

    func noLongerPaired(with who: String) -> String { "\(device.thisFirst) is no longer paired with \(who)" }
    let whyNoLongerPaired = "It was taken off the server's list of devices. Pair it again to go on watching; what you watched is still here."
    func anotherAnswers(for who: String) -> String { "Another server answers in place of \(who)" }
    var whyAnotherAnswers: String { "\(device.thisFirst) was not paired with it, and sent it nothing. If yours was set up anew, pair again. If not, check which network \(device.this) is on." }
    let pairAgain = "Pair again"
}
