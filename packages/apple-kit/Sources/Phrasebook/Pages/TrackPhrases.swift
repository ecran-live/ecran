import Domain

/// A file's sound and subtitles, as the player's panel lists them, and
/// how the subtitles look.
public protocol TrackPhrases: Sendable {
    // The panel's three columns.
    var subtitles: String { get }
    var audio: String { get }
    var subtitleStyle: String { get }
    var fileHasNoSubtitles: String { get }
    var fileHasNoSound: String { get }
    /// The first of the subtitles' list.
    var off: String { get }
    /// A track whose file names no language and gives it no name.
    func track(_ number: Int) -> String
    /// The small print of a subtitle track.
    var onlyTheForeignParts: String { get }
    var withTheSoundsDescribed: String { get }
    /// A sound track that is neither mono, stereo, 5.1 nor 7.1.
    func channels(_ count: Int) -> String

    // For the bar over a paused picture.
    var noSubtitlesInThisFile: String { get }
    /// "English subtitles", "English audio".
    func subtitles(in language: String) -> String
    func audio(in language: String) -> String
    var subtitlesOn: String { get }
    var subtitlesOff: String { get }

    // How the subtitles look.
    func size(_ size: SubtitleLook.Size) -> String
    var background: String { get }
    var aDarkBoxBehindThem: String { get }
    /// "Large, on a dark background", for the settings' line.
    func onADarkBackground(_ size: String) -> String
    /// Read aloud: "Size: Medium".
    func sizeLabel(_ size: String) -> String
    /// Read aloud for the sample: "Sample subtitles, large, on a dark
    /// background".
    func sample(_ size: SubtitleLook.Size, hasBackground: Bool) -> String
}
