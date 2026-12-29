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
    let ifYouWereInvited = "Invited by somebody? Type it on the page your link opened."
    let orPointACamera = "Or point a phone's camera here"
    let waitingForTheCode = "Waiting for the code to be typed"
    let thatWasAnotherCode = "The server was given another code. Here is a new one."
    func notAnswering(_ who: String) -> String { "\(who) is not answering. This page keeps asking." }
    let chooseAnotherServer = "Choose another server"
    let openTheServersPage = "Open the server's page"
    let copyTheCode = "Copy the code"
    let codeCopied = "Copied"

    func noLongerPaired(with who: String) -> String { "\(device.thisFirst) is no longer paired with \(who)" }
    let whyNoLongerPaired = "It was taken off the server's list of devices. Pair it again to go on watching; what you watched is still here."
    func anotherAnswers(for who: String) -> String { "Another server answers in place of \(who)" }
    var whyAnotherAnswers: String { "\(device.thisFirst) was not paired with it, and sent it nothing. If yours was set up anew, pair again. If not, check which network \(device.this) is on." }
    let pairAgain = "Pair again"
}
