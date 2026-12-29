import Domain

struct RomanianTracks: TrackPhrases {
    let subtitles = "Subtitrare"
    let audio = "Audio"
    let subtitleStyle = "Stilul subtitrării"
    let fileHasNoSubtitles = "Acest fișier nu are subtitrare."
    let fileHasNoSound = "Acest fișier nu are sunet."
    let off = "Oprită"
    func track(_ number: Int) -> String { "Pista \(number)" }
    let onlyTheForeignParts = "Doar părțile în altă limbă"
    let withTheSoundsDescribed = "Cu sunetele descrise"
    func channels(_ count: Int) -> String { RomanianCount.of(count, one: "canal", many: "canale") }

    let noSubtitlesInThisFile = "Fișierul nu are subtitrare"
    func subtitles(in language: String) -> String { "Subtitrare în \(language.lowercased())" }
    func audio(in language: String) -> String { "Audio în \(language.lowercased())" }
    let subtitlesOn = "Subtitrare pornită"
    let subtitlesOff = "Subtitrare oprită"

    func size(_ size: SubtitleLook.Size) -> String {
        switch size {
        case .small: return "Mică"
        case .medium: return "Medie"
        case .large: return "Mare"
        }
    }

    let background = "Fundal"
    let aDarkBoxBehindThem = "O casetă închisă la culoare în spatele ei"
    func onADarkBackground(_ size: String) -> String { "\(size), pe fundal închis" }
    func sizeLabel(_ size: String) -> String { "Mărime: \(size)" }
    func sample(_ size: SubtitleLook.Size, hasBackground: Bool) -> String {
        "Exemplu de subtitrare, \(self.size(size).lowercased())" + (hasBackground ? ", pe fundal închis" : ", fără fundal")
    }
}
