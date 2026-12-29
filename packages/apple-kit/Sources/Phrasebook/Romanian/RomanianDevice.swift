/// How Romanian names the device the app runs on, in its sentences.
struct RomanianDevice: Sendable {
    /// "acest Apple TV", inside a sentence.
    let acest: String
    /// "Acest Apple TV", at a sentence's beginning.
    let acestFirst: String
    /// "acestui Apple TV": whose it is, or to which.
    let acestui: String
    /// What goes back or stops: the remote's "Menu", a keyboard's "Esc",
    /// a touched screen's button "Înapoi".
    let back: String
    /// What plays and pauses: the remote's "redare", a keyboard's
    /// "Spațiu", a touched screen's button "Redare".
    let play: String
    /// What brings up a poster's own choices, at a sentence's beginning,
    /// with the word that leads to what it is done to: "Ține apăsat pe"
    /// on a remote and under a finger, "Dă clic dreapta pe" under a
    /// pointer.
    let holdFirst: String
    /// What takes a button, as it is told to somebody: "apasă" on a
    /// remote, "dă clic pe" under a pointer, "atinge" under a finger.
    let press: String
    /// The same as a thing done, with the word that leads to what it is
    /// done to, at a sentence's beginning ("O apăsare pe", "Un clic pe"),
    /// and alone inside one ("o apăsare", "un clic").
    let aPressOnFirst: String
    let aPress: String
    /// What somebody who is still there touches: "telecomanda",
    /// "tastatura sau cursorul", or "ecranul".
    let hands: String
    /// The device itself, for a sentence that is another one on it.
    let kind: Device

    init(_ device: Device) {
        kind = device
        switch device {
        case .appleTV:
            acest = "acest Apple TV"
            acestFirst = "Acest Apple TV"
            acestui = "acestui Apple TV"
            back = "Menu"
            play = "redare"
            holdFirst = "Ține apăsat pe"
            press = "apasă"
            aPressOnFirst = "O apăsare pe"
            aPress = "o apăsare"
            hands = "telecomanda"
        case .mac:
            acest = "acest Mac"
            acestFirst = "Acest Mac"
            acestui = "acestui Mac"
            back = "Esc"
            play = "Spațiu"
            holdFirst = "Dă clic dreapta pe"
            press = "dă clic pe"
            aPressOnFirst = "Un clic pe"
            aPress = "un clic"
            hands = "tastatura sau cursorul"
        case .iPhone, .iPad:
            let name = device == .iPhone ? "iPhone" : "iPad"
            acest = "acest \(name)"
            acestFirst = "Acest \(name)"
            acestui = "acestui \(name)"
            back = "Înapoi"
            play = "Redare"
            holdFirst = "Ține apăsat pe"
            press = "atinge"
            aPressOnFirst = "O atingere pe"
            aPress = "o atingere"
            hands = "ecranul"
        }
    }
}
