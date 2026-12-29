import Foundation

// The sound and the words of a file, in the app's own terms. The engine
// lists what the file holds and which of it is on; what somebody chose
// is kept in words that hold for the series' other files (a language,
// not a track's number).

/// One audio or subtitle track of the file that plays.
public struct MediaTrack: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        case audio, subtitles
    }

    public let kind: Kind
    /// The engine's number for it in this file. Another file numbers its own.
    public let id: Int
    /// As the file says it: "eng", "en", "rum", "pt-BR"; nil when it does not.
    public let language: String?
    /// The file's own name for it: "Commentary", "SDH", "Latin, Serbia".
    public let name: String?
    /// As the engine names it: "eac3", "subrip", "hdmv_pgs_subtitle".
    public let codec: String?
    /// Audio: how many channels.
    public let channels: Int?
    /// Subtitles: only the lines the picture needs (a foreign language spoken).
    public let isForced: Bool
    /// Subtitles: with the sounds written out, for the hard of hearing.
    public let isForHardOfHearing: Bool
    /// It is the one that plays, or shows, now.
    public let isOn: Bool

    public init(kind: Kind, id: Int, language: String? = nil, name: String? = nil, codec: String? = nil,
                channels: Int? = nil, isForced: Bool = false, isForHardOfHearing: Bool = false, isOn: Bool = false) {
        self.kind = kind
        self.id = id
        self.language = language
        self.name = name
        self.codec = codec
        self.channels = channels
        self.isForced = isForced
        self.isForHardOfHearing = isForHardOfHearing
        self.isOn = isOn
    }
}

/// A track somebody chose, in words that can find its like in another
/// file of the same series.
public struct TrackWish: Hashable, Sendable {
    /// `LanguageCode.canonical`: "en", "ro", "pt-br"; nil: the file did not say.
    public var language: String?
    public var name: String?
    public var channels: Int?
    public var isForced: Bool
    public var isForHardOfHearing: Bool

    public init(language: String? = nil, name: String? = nil, channels: Int? = nil, isForced: Bool = false,
                isForHardOfHearing: Bool = false) {
        self.language = language
        self.name = name
        self.channels = channels
        self.isForced = isForced
        self.isForHardOfHearing = isForHardOfHearing
    }

    public init(_ track: MediaTrack) {
        self.init(language: LanguageCode.canonical(track.language), name: track.name, channels: track.channels,
                  isForced: track.isForced, isForHardOfHearing: track.isForHardOfHearing)
    }
}

/// What somebody chose to read.
public enum SubtitleWish: Hashable, Sendable {
    case off
    case track(TrackWish)
}

/// What somebody chose to hear and to read for a film or a series. Nil
/// where nothing was ever chosen: the file's own defaults then stand.
public struct TrackChoice: Hashable, Sendable {
    public var audio: TrackWish?
    public var subtitles: SubtitleWish?

    public init(audio: TrackWish? = nil, subtitles: SubtitleWish? = nil) {
        self.audio = audio
        self.subtitles = subtitles
    }

    public var isEmpty: Bool { audio == nil && subtitles == nil }
}

/// A file's language tags, brought to one spelling. Files say "eng",
/// "en", "EN", "rum", "ron" and "ro-RO" for what a person calls two
/// languages.
public enum LanguageCode {
    /// "en", "ro", "pt-br"; nil for no tag, or one that says nothing ("und").
    public static func canonical(_ tag: String?) -> String? {
        guard let tag else { return nil }
        let parts = tag.lowercased().replacingOccurrences(of: "_", with: "-")
            .split(separator: "-").map(String.init)
        guard let first = parts.first, !first.isEmpty, !saysNothing.contains(first) else { return nil }
        let modern = bibliographic[first] ?? first
        let short = modern.count == 3 ? (Locale.LanguageCode(modern).identifier(.alpha2) ?? modern) : modern
        return ([short] + parts.dropFirst()).joined(separator: "-")
    }

    /// The language without its region or script: "pt" of "pt-br".
    public static func base(of canonical: String) -> String {
        canonical.split(separator: "-").first.map(String.init) ?? canonical
    }

    private static let saysNothing: Set<String> = ["und", "zxx", "mis", "mul", "unk", "xx"]

    /// ISO 639-2's second spelling of twenty languages, which Matroska
    /// files use and nothing else does.
    private static let bibliographic = [
        "alb": "sqi", "arm": "hye", "baq": "eus", "bur": "mya", "chi": "zho", "cze": "ces", "dut": "nld",
        "fre": "fra", "geo": "kat", "ger": "deu", "gre": "ell", "ice": "isl", "mac": "mkd", "mao": "mri",
        "may": "msa", "per": "fas", "rum": "ron", "slo": "slk", "tib": "bod", "wel": "cym",
    ]
}
