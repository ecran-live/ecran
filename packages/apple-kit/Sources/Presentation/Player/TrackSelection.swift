import Domain
import Phrasebook

/// The file's audio and subtitle tracks through one play: what a choice
/// kept for the series means for this file, and what a press on the
/// panel asks of the engine and keeps for the next file.
struct TrackSelection {
    /// For the engine: play this track of the kind; nil, none of them.
    struct Order: Equatable {
        let kind: MediaTrack.Kind
        let track: Int?
        /// Nobody chose it: it is what stands where nothing was chosen
        /// (`PreferredSubtitles`).
        var standsByDefault = false
    }

    /// Nil until the engine has listed them.
    private(set) var tracks: [MediaTrack]?
    /// What is kept for the film or the series: as it was found, then as
    /// the panel changed it.
    private(set) var choice: TrackChoice
    private var keptChoiceApplied = false
    /// What whoever is watching reads, where nothing is kept for the
    /// film or the series.
    private let preferred: PreferredSubtitles

    init(kept: TrackChoice?, reads: SubtitleLanguage = .standard) {
        choice = kept ?? TrackChoice()
        preferred = PreferredSubtitles(reads: reads)
    }

    /// The engine listed the file's tracks. The first time, what the kept
    /// choice means for this file comes back as orders: none where the
    /// file already plays it that way, or has nothing like it. Where no
    /// subtitles were ever chosen for the film or the series, what the
    /// profile reads stands: its language is on if the file has it, and
    /// for a profile that reads none the file's own are turned off. That
    /// is an order too, and it is not kept as anybody's choice.
    mutating func listed(_ tracks: [MediaTrack]) -> [Order] {
        self.tracks = tracks
        guard !keptChoiceApplied else { return [] }
        keptChoiceApplied = true
        var orders: [Order] = []
        if let wish = choice.audio, let match = TrackMatch.track(for: wish, among: of(.audio)), !match.isOn {
            orders.append(Order(kind: .audio, track: match.id))
        }
        switch choice.subtitles {
        case .off:
            if on(.subtitles) != nil { orders.append(Order(kind: .subtitles, track: nil)) }
        case .track(let wish):
            if let match = TrackMatch.track(for: wish, among: of(.subtitles)), !match.isOn {
                orders.append(Order(kind: .subtitles, track: match.id))
            }
        case nil:
            if preferred.reads == .off {
                if on(.subtitles) != nil { orders.append(Order(kind: .subtitles, track: nil, standsByDefault: true)) }
            } else if let standing = preferred.standing(among: of(.subtitles)), !standing.isOn {
                orders.append(Order(kind: .subtitles, track: standing.id, standsByDefault: true))
            }
        }
        return orders
    }

    /// The language the profile reads, where the file has no subtitles
    /// in it: "ro". Nil: it has them, the profile reads none, or the
    /// file's tracks are not known yet.
    var languageNotInTheFile: String? {
        tracks == nil ? nil : preferred.missing(among: of(.subtitles))
    }

    /// A press on the panel: the order for the engine, and the choice to
    /// keep is now this. Nil when the file has no such track.
    mutating func chose(_ kind: MediaTrack.Kind, track id: Int?) -> Order? {
        guard let id else {
            // Sound cannot be chosen away; subtitles can.
            guard kind == .subtitles, tracks != nil else { return nil }
            choice.subtitles = .off
            return Order(kind: .subtitles, track: nil)
        }
        guard let track = track(kind, id) else { return nil }
        switch kind {
        case .audio: choice.audio = TrackWish(track)
        case .subtitles: choice.subtitles = .track(TrackWish(track))
        }
        return Order(kind: kind, track: id)
    }

    func track(_ kind: MediaTrack.Kind, _ id: Int) -> MediaTrack? {
        of(kind).first { $0.id == id }
    }

    /// What the panel lists; nil until the file's tracks are known.
    var menu: PlayerScreen.TrackMenu? { menu(in: .english) }

    func menu(in phrases: Phrasebook) -> PlayerScreen.TrackMenu? {
        guard let tracks else { return nil }
        // "Off", then the profile's language and the household's other
        // one, a line, and the rest.
        let subtitles = preferred.arranged(of(.subtitles))
        let listed = subtitles.first + subtitles.rest
        let off = PlayerScreen.TrackOption(track: nil, label: phrases.tracks.off, detail: nil, isOn: on(.subtitles) == nil)
        let line = subtitles.first.isEmpty || subtitles.rest.isEmpty ? nil : 1 + subtitles.first.count
        return PlayerScreen.TrackMenu(subtitles: listed.isEmpty ? [] : [off] + listed.map { option($0, in: phrases) },
                                      audio: of(.audio).map { option($0, in: phrases) },
                                      summary: TrackWords.summary(of: tracks, in: phrases),
                                      subtitlesLineAfter: line)
    }

    private func of(_ kind: MediaTrack.Kind) -> [MediaTrack] {
        (tracks ?? []).filter { $0.kind == kind }
    }

    private func on(_ kind: MediaTrack.Kind) -> MediaTrack? {
        of(kind).first(where: \.isOn)
    }

    private func option(_ track: MediaTrack, in phrases: Phrasebook) -> PlayerScreen.TrackOption {
        PlayerScreen.TrackOption(track: track.id, label: TrackWords.name(of: track, among: tracks ?? [], in: phrases),
                                 detail: TrackWords.detail(of: track, in: phrases), isOn: track.isOn)
    }
}
