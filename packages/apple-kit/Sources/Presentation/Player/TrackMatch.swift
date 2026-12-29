import Domain

/// Which track of a file a kept wish means. The language has to be the
/// same one, after the tags are brought to one spelling: a file without
/// it gets no order at all and plays as it is. No guessing at a "close"
/// language (the project's rule for names holds here too: a missed match
/// is a lesser fault than a wrong one).
enum TrackMatch {
    /// Among tracks of one kind. Where several speak the language, the
    /// one most like the wish: the same name first, then the same kind
    /// of subtitles, then the same channels; the file's order breaks a tie.
    static func track(for wish: TrackWish, among tracks: [MediaTrack]) -> MediaTrack? {
        var same = tracks.filter { LanguageCode.canonical($0.language) == wish.language }
        if same.isEmpty, let language = wish.language {
            // "ro-ro" was chosen and this file says "rum", or the other
            // way round: the same language, tagged with or without a
            // country. A country is held to only where the file has it.
            let base = LanguageCode.base(of: language)
            same = tracks.filter { LanguageCode.canonical($0.language).map(LanguageCode.base(of:)) == base }
        }
        var best: (track: MediaTrack, likeness: Int)?
        for track in same {
            let likeness = likeness(of: track, to: wish)
            if best.map({ likeness > $0.likeness }) ?? true { best = (track, likeness) }
        }
        return best?.track
    }

    private static func likeness(of track: MediaTrack, to wish: TrackWish) -> Int {
        var points = 0
        if spelled(track.name) == spelled(wish.name) { points += 8 }
        if track.isForced == wish.isForced { points += 4 }
        if track.isForHardOfHearing == wish.isForHardOfHearing { points += 2 }
        if track.channels == wish.channels { points += 1 }
        return points
    }

    private static func spelled(_ name: String?) -> String {
        (name ?? "").lowercased().filter { $0.isLetter || $0.isNumber }
    }
}
