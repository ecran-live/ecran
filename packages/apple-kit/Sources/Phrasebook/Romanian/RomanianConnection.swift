struct RomanianConnection: ConnectionPhrases {
    let device: RomanianDevice

    let connection = "CONEXIUNE"
    let version = "Versiune"
    let waitingOn = "Se așteaptă"
    let speed = "Viteză"
    let nothingArriving = "nu sosește nimic"
    let serverAnsweredIn = "Serverul a răspuns în"
    let ahead = "În avans"
    var onThisDevice: String { "Pe \(device.acest)" }
    func theWholeFile(_ size: String) -> String { "tot fișierul, \(size)" }
    func part(_ local: String, of size: String) -> String { "\(local) din \(size)" }
    let connections = "Conexiuni"
    func connections(_ count: Int, hung: Int) -> String { "\(count), \(hung) blocate" }
    let stalls = "Blocaje"
}
