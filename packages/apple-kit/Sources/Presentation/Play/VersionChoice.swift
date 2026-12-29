import Domain

/// Which of the server's rows the app plays when nobody chose one. The
/// server ranks them, so its first is the answer; except that a series
/// stays on the release it was last played from (one pack for a whole
/// season: the same picture, the same sound, and often already on the
/// server's disk).
enum VersionChoice {
    enum Reason: String, Equatable {
        case sameRelease = "the release last played"
        case first = "the server's first"
    }

    /// `rows` in the server's order. Nil when none of them is offered.
    static func pick(from rows: [StreamRow], preferring release: String?) -> (row: StreamRow, why: Reason)? {
        let offered = rows.filter { $0.isOffered && $0.url != nil }
        if let release, let same = offered.first(where: { $0.release == release }) { return (same, .sameRelease) }
        return offered.first.map { ($0, .first) }
    }

    /// The release the last play of this film, or of this episode's
    /// series, came from.
    static func lastRelease(for intent: PlayIntent, in history: any WatchHistory) -> String? {
        switch intent.playable {
        case .film:
            return history.entry(of: intent.playable)?.release
        case .episode(let seriesID, _, _):
            return history.entries().first { $0.title?.id == seriesID && $0.release != nil }?.release
        }
    }
}
