import Domain

struct EnglishTracks: TrackPhrases {
    let subtitles = "Subtitles"
    let audio = "Audio"
    let subtitleStyle = "Subtitle style"
    let fileHasNoSubtitles = "This file has no subtitles."
    let fileHasNoSound = "This file has no sound."
    let off = "Off"
    func track(_ number: Int) -> String { "Track \(number)" }
    let onlyTheForeignParts = "Only the foreign parts"
    let withTheSoundsDescribed = "With the sounds described"
    func channels(_ count: Int) -> String { "\(count) channels" }

    let noSubtitlesInThisFile = "No subtitles in this file"
    func subtitles(in language: String) -> String { "\(language) subtitles" }
    func audio(in language: String) -> String { "\(language) audio" }
    let subtitlesOn = "Subtitles on"
    let subtitlesOff = "Subtitles off"

    func size(_ size: SubtitleLook.Size) -> String {
        switch size {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    let background = "Background"
    let aDarkBoxBehindThem = "A dark box behind them"
    func onADarkBackground(_ size: String) -> String { "\(size), on a dark background" }
    func sizeLabel(_ size: String) -> String { "Size: \(size)" }
    func sample(_ size: SubtitleLook.Size, hasBackground: Bool) -> String {
        "Sample subtitles, \(self.size(size).lowercased())" + (hasBackground ? ", on a dark background" : ", no background")
    }
}
