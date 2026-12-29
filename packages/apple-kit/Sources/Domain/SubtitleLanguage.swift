import Foundation

/// What somebody reads: the subtitles that are on in a film or a series
/// for which nothing was chosen (`TrackChoice`, which comes first where
/// there is one). It says nothing of how they are drawn (`SubtitleLook`).
public enum SubtitleLanguage: Hashable, Sendable {
    /// A language without its region, as `LanguageCode.base` spells it:
    /// "en", "ro".
    case language(String)
    /// None: a file plays with its subtitles off.
    case off

    /// Until somebody chooses otherwise: English, which was on for
    /// everybody before a profile had a language of its own.
    public static let standard = SubtitleLanguage.language("en")
}
