struct EnglishConnection: ConnectionPhrases {
    let device: EnglishDevice

    let connection = "CONNECTION"
    let version = "Version"
    let waitingOn = "Waiting on"
    let speed = "Speed"
    let nothingArriving = "nothing arriving"
    let serverAnsweredIn = "Server answered in"
    let ahead = "Ahead"
    var onThisDevice: String { "On \(device.this)" }
    func theWholeFile(_ size: String) -> String { "the whole file, \(size)" }
    func part(_ local: String, of size: String) -> String { "\(local) of \(size)" }
    let connections = "Connections"
    func connections(_ count: Int, hung: Int) -> String { "\(count), \(hung) hung" }
    let stalls = "Stalls"
}
