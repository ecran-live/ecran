/// How English names the device the app runs on, in its sentences.
struct EnglishDevice: Sendable {
    /// "this Apple TV", inside a sentence.
    let this: String
    /// "This Apple TV", at a sentence's beginning.
    let thisFirst: String
    /// "The Apple TV's", at a sentence's beginning.
    let itsFirst: String
    /// What goes back or stops: the remote's "Menu", a keyboard's "Esc",
    /// a touched screen's button "Back".
    let back: String
    /// What plays and pauses: the remote's "play", a keyboard's "Space",
    /// a touched screen's button "Play".
    let play: String
    /// What brings up a poster's own choices, at a sentence's beginning:
    /// "Hold" on a remote, "Right-click" under a pointer, "Touch and
    /// hold" under a finger.
    let holdFirst: String
    /// What takes a button: "press" on a remote, "click" under a
    /// pointer, "tap" under a finger.
    let press: String
    /// The same as a thing done, with what it is done to, at a
    /// sentence's beginning ("A press of", "A click on", "A tap on"),
    /// and alone inside one ("a press", "a click", "a tap").
    let aPressOfFirst: String
    let aPress: String
    /// What somebody who is still there touches: "the remote", "the
    /// keyboard or the pointer", or "the screen".
    let hands: String
    /// The device itself, for a sentence that is another one on it.
    let kind: Device

    init(_ device: Device) {
        kind = device
        switch device {
        case .appleTV:
            this = "this Apple TV"
            thisFirst = "This Apple TV"
            itsFirst = "The Apple TV's"
            back = "Menu"
            play = "play"
            holdFirst = "Hold"
            press = "press"
            aPressOfFirst = "A press of"
            aPress = "a press"
            hands = "the remote"
        case .mac:
            this = "this Mac"
            thisFirst = "This Mac"
            itsFirst = "The Mac's"
            back = "Esc"
            play = "Space"
            holdFirst = "Right-click"
            press = "click"
            aPressOfFirst = "A click on"
            aPress = "a click"
            hands = "the keyboard or the pointer"
        case .iPhone, .iPad:
            let name = device == .iPhone ? "iPhone" : "iPad"
            this = "this \(name)"
            thisFirst = "This \(name)"
            itsFirst = "The \(name)'s"
            back = "Back"
            play = "Play"
            holdFirst = "Touch and hold"
            press = "tap"
            aPressOfFirst = "A tap on"
            aPress = "a tap"
            hands = "the screen"
        }
    }
}
