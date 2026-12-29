import Domain
import Observation
import Phrasebook

/// A title's trailer on the whole screen, asked for with the "Trailer"
/// button: what the page says of it, and what is on when it begins.
///
/// Both are the file's own. Its quality is its picture's size, read when
/// the file is opened (the server is asked nothing for it). Its
/// subtitles are the ones in the file, which the server keeps where the
/// trailer's uploader wrote any; those in the language whoever is
/// watching reads are on where the file has them, as in a play where
/// nothing was chosen (`PreferredSubtitles`), and the player's own bar
/// turns them off. Nothing of that is kept: a trailer is not a play.
@MainActor
@Observable
public final class TrailerPageModel {
    public let trailer: Trailer
    /// The title's name.
    public let name: String
    /// "1080p"; nil until the file is opened.
    public private(set) var quality: String?
    /// "English": the subtitles that came on by themselves; nil: none did.
    public private(set) var subtitles: String?
    @ObservationIgnored private let log: any EventLog
    @ObservationIgnored private let preferred: PreferredSubtitles

    @ObservationIgnored private let phrases: Phrasebook

    public init(trailer: Trailer, name: String, reads: SubtitleLanguage = .standard, log: any EventLog,
                phrases: Phrasebook = .english) {
        self.phrases = phrases
        self.trailer = trailer
        self.name = name
        preferred = PreferredSubtitles(reads: reads)
        self.log = log
    }

    /// The line under the title's name in the player's bar: "Trailer ·
    /// 1080p"; "Trailer" while the file's size is not known.
    public var byline: String {
        quality.map(phrases.title.trailer(quality:)) ?? phrases.title.trailer
    }

    /// The file was opened: its picture's size, and its subtitle tracks
    /// in the file's order. Answers the track to turn on; nil: none.
    public func opened(width: Int, height: Int, subtitles tracks: [MediaTrack]) -> MediaTrack? {
        quality = TrailerQuality.name(width: width, height: height)
        let standing = preferred.standing(among: tracks)
        subtitles = standing.map { TrackWords.name(of: $0, among: tracks, in: phrases) }
        // The log names them in English, whatever the app speaks.
        let inEnglish = standing.map { TrackWords.name(of: $0, among: tracks) }
        // The system's player lists every subtitle track a second time,
        // as one "of only the foreign parts": those are not counted.
        let whole = tracks.filter { !$0.isForced }
        let read: String
        if let inEnglish {
            read = "\(inEnglish) subtitles on, what this profile reads"
        } else if whole.isEmpty {
            read = "no subtitles in its file"
        } else if case .language(let code) = preferred.reads {
            let others = whole.map { TrackWords.name(of: $0, among: whole) }.joined(separator: ", ")
            read = "no \(Phrasebook.english.languageName(of: code) ?? code) subtitles in its file (\(others)), none on"
        } else {
            read = "none on: this profile reads none"
        }
        log.note("title \(trailer.titleID): trailer \(quality ?? "of no known size") (\(width) by \(height)), \(read)")
        return standing
    }

    public func played() {
        log.note("title \(trailer.titleID): trailer played to its end")
    }

    public func failed() {
        log.note("title \(trailer.titleID): trailer did not play")
    }
}
