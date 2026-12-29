import Domain

/// Which subtitles lead, and which are on by themselves, for whoever is
/// watching.
///
/// The household's languages have an order (`household`: English,
/// then Romanian), and each profile reads one of them, or none: a
/// language per profile, under a film's or a series' own choice. The
/// profile's language leads the panel's list,
/// then the household's other one, a line, and every other language;
/// and where nothing was ever chosen for a film or a series, the
/// profile's language is on if the file has it.
///
/// A language is told by the file's own tag, brought to one spelling
/// (`LanguageCode`): a track the file does not tag is not guessed at.
struct PreferredSubtitles: Equatable {
    /// The household's languages, in its order.
    static let household = ["en", "ro"]
    /// What a profile can be given to read: each of them, or none.
    static let choices: [SubtitleLanguage] = household.map(SubtitleLanguage.language) + [.off]

    let reads: SubtitleLanguage

    init(reads: SubtitleLanguage = .standard) {
        self.reads = reads
    }

    /// The profile's own first, then the household's others in its order.
    var languages: [String] {
        guard case .language(let own) = reads else { return Self.household }
        return [own] + Self.household.filter { $0 != own }
    }

    /// Where the track's language stands among them; nil: not one of them.
    func rank(of track: MediaTrack) -> Int? {
        Self.language(of: track).flatMap(languages.firstIndex(of:))
    }

    /// A file's subtitles as the panel lists them: these languages
    /// first, in their order, then the rest; each part in the file's
    /// own order.
    func arranged(_ subtitles: [MediaTrack]) -> (first: [MediaTrack], rest: [MediaTrack]) {
        var first: [MediaTrack] = []
        for index in languages.indices {
            first += subtitles.filter { rank(of: $0) == index }
        }
        return (first, subtitles.filter { rank(of: $0) == nil })
    }

    /// The subtitles that are on where nobody chose any for the title:
    /// the profile's language, every line of it. Of several such tracks
    /// the plain one, before the one with the sounds described; a track
    /// of only the foreign parts is never taken for it. Nil: the file
    /// has none in that language and plays as it is, also where it has
    /// the household's other one; or the profile reads none.
    func standing(among subtitles: [MediaTrack]) -> MediaTrack? {
        let whole = whole(among: subtitles)
        return whole.first { !$0.isForHardOfHearing } ?? whole.first
    }

    /// The language the profile reads, where the file has no subtitles
    /// in it with every line: what subtitles from outside the file
    /// would be for. Nil: the file has them, or the profile reads none.
    func missing(among subtitles: [MediaTrack]) -> String? {
        guard case .language(let own) = reads, whole(among: subtitles).isEmpty else { return nil }
        return own
    }

    private func whole(among subtitles: [MediaTrack]) -> [MediaTrack] {
        guard case .language(let own) = reads else { return [] }
        return subtitles.filter { Self.language(of: $0) == own && !$0.isForced }
    }

    private static func language(of track: MediaTrack) -> String? {
        LanguageCode.canonical(track.language).map(LanguageCode.base(of:))
    }
}
