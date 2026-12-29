import Domain
import Foundation
import Phrasebook

/// A file's tracks in words somebody can choose by: the language as a
/// person names it. The file's own name for the track and its exact
/// facts stay as small print.
public enum TrackWords {

    /// "English", "Romanian": the language, without the country a file
    /// may tag it with ("ro-RO"). The country or the script is said only
    /// where it tells two of the file's tracks apart: "Portuguese
    /// (Brazil)" beside "Portuguese (Portugal)". A track whose file names
    /// no language goes by the file's name for it, or by its number.
    public static func name(of track: MediaTrack, among tracks: [MediaTrack] = [], in phrases: Phrasebook = .english) -> String {
        if let code = LanguageCode.canonical(track.language) {
            let base = LanguageCode.base(of: code)
            let hasSibling = tracks.contains { other in
                guard other.kind == track.kind, let its = LanguageCode.canonical(other.language) else { return false }
                return its != code && LanguageCode.base(of: its) == base
            }
            if hasSibling, let exact = phrases.languageName(of: code) { return exact }
            if let language = phrases.languageName(of: base) { return language }
        }
        if let name = track.name, !name.isEmpty { return name }
        return phrases.tracks.track(track.id)
    }

    /// The small print under it: "5.1 · ac3 · Commentary", "Only the
    /// foreign parts · Latin, Serbia"; nil when there is nothing to add.
    public static func detail(of track: MediaTrack, in phrases: Phrasebook = .english) -> String? {
        var parts: [String] = []
        if track.kind == .audio {
            if let channels = track.channels { parts.append(layout(of: channels, in: phrases.tracks)) }
            if let codec = track.codec { parts.append(codec) }
        } else {
            if track.isForced { parts.append(phrases.tracks.onlyTheForeignParts) }
            if track.isForHardOfHearing { parts.append(phrases.tracks.withTheSoundsDescribed) }
        }
        // The file's own name, unless it was already used as the name.
        if let name = track.name, !name.isEmpty, language(of: track, in: phrases) != nil { parts.append(name) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// A size of the subtitles, as the panel lists it.
    public static func name(of size: SubtitleLook.Size, in tracks: any TrackPhrases = Phrasebook.english.tracks) -> String {
        tracks.size(size)
    }

    /// For the log: "large, on a dark background".
    public static func look(_ look: SubtitleLook) -> String {
        name(of: look.size).lowercased() + (look.hasBackground ? ", on a dark background" : ", no background")
    }

    /// For the bar over a paused picture: "Subtitles off · English audio".
    public static func summary(of tracks: [MediaTrack], in phrases: Phrasebook = .english) -> String {
        let words = phrases.tracks
        let subtitles = tracks.filter { $0.kind == .subtitles }
        var parts: [String] = []
        if subtitles.isEmpty {
            parts.append(words.noSubtitlesInThisFile)
        } else if let on = subtitles.first(where: \.isOn) {
            parts.append(language(of: on, in: phrases).map(words.subtitles(in:)) ?? words.subtitlesOn)
        } else {
            parts.append(words.subtitlesOff)
        }
        if let on = tracks.first(where: { $0.kind == .audio && $0.isOn }), let language = language(of: on, in: phrases) {
            parts.append(words.audio(in: language))
        }
        return parts.joined(separator: " · ")
    }

    /// For the log: every track by its number, as the file says it.
    /// "1 audio: #1 en ac3 5.1 (on) · 2 subtitles: #1 en, #2 ro (on)"
    public static func inventory(of tracks: [MediaTrack]) -> String {
        [MediaTrack.Kind.audio, .subtitles].map { kind in
            let mine = tracks.filter { $0.kind == kind }
            let list = mine.map { track in
                var words = ["#\(track.id)", LanguageCode.canonical(track.language) ?? "?"]
                if kind == .audio {
                    if let codec = track.codec { words.append(codec) }
                    if let channels = track.channels { words.append(layout(of: channels)) }
                }
                if track.isForced { words.append("forced") }
                if track.isOn { words.append("(on)") }
                return words.joined(separator: " ")
            }
            let head = "\(mine.count) \(kind == .audio ? "audio" : "subtitles")"
            return list.isEmpty ? head : "\(head): \(list.joined(separator: ", "))"
        }
        .joined(separator: " · ")
    }

    /// An order in the log's words: "subtitles off", "audio #2 Romanian".
    public static func order(_ kind: MediaTrack.Kind, track: MediaTrack?) -> String {
        guard let track else { return "\(kind.rawValue) off" }
        return "\(kind.rawValue) #\(track.id) \(name(of: track))"
    }

    /// The track's language, without its country.
    private static func language(of track: MediaTrack, in phrases: Phrasebook = .english) -> String? {
        LanguageCode.canonical(track.language).flatMap { phrases.languageName(of: LanguageCode.base(of: $0)) }
    }

    private static func layout(of channels: Int, in tracks: any TrackPhrases = Phrasebook.english.tracks) -> String {
        switch channels {
        case 1: return "mono"
        case 2: return "stereo"
        case 6: return "5.1"
        case 8: return "7.1"
        default: return tracks.channels(channels)
        }
    }
}
