struct RomanianMyList: MyListPhrases {
    let device: RomanianDevice

    let nothingOnTheList = "Lista este goală"
    var howToAdd: String { "\(device.holdFirst) un poster sau \(device.press) Lista mea pe pagina unui titlu ca să îl pui aici." }
    let removeFromMyList = "Elimină din Lista mea"

    let newestFirst = "Cele mai noi"
    let aToZ = "De la A la Z"
    let all = "Toate"
    let series = "Seriale"
    let films = "Filme"
    func order(_ label: String) -> String { "Ordine: \(label)" }
    func show(_ label: String) -> String { "Arată: \(label)" }

    let nothingYet = "Încă nu este nimic în ea."
    func series(_ count: Int) -> String { RomanianCount.of(count, one: "serial", many: "seriale") }
    func films(_ count: Int) -> String { RomanianCount.of(count, one: "film", many: "filme") }
    func titles(_ count: Int, _ parts: [String]) -> String {
        "\(RomanianCount.of(count, one: "titlu", many: "titluri")): \(parts.joined(separator: ", "))"
    }
}
