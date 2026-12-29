import Domain
import Foundation

/// What a play on another device becomes in this Apple TV's history.
/// A rule of its own, with no service and no store.
///
/// - **What this Apple TV knows as lately or later stands.** Its own
///   plays come back from the service a moment after they were told,
///   and a play taken up here after one elsewhere is the newer word.
/// - **A finished play is a finished one here**, with its time.
/// - **A place left elsewhere is a part of the whole**, which is
///   seconds only against a length: the file's own where it played
///   here before, else how long the service says it runs. With neither
///   there is no place to go on from, and nothing is kept. The place is
///   then judged as one left here is (`ResumePoint`): too early to
///   matter, a place to go on from, or in the credits.
/// - **An episode the catalogue does not list is not kept**: the
///   service numbers some series otherwise, and nothing is guessed.
enum ElsewhereRule {
    /// A local entry within this much before the play elsewhere is the same play, told from here.
    static let sameWithin: TimeInterval = 60

    enum Verdict: Equatable {
        case keep(WatchEntry)
        /// This Apple TV knows as much, or something newer.
        case knownHere
        /// The catalogue has no such episode.
        case notListed
        /// A place with no length to count it against, or too early to matter.
        case noPlace
    }

    static func verdict(on play: PlayedElsewhere, local: WatchEntry?, detail: TitleDetail) -> Verdict {
        if let local, local.at >= play.at.addingTimeInterval(-sameWithin) { return .knownHere }
        var episode: Episode?
        if case .episode(_, let season, let number) = play.playable {
            episode = detail.episodes.first { $0.season == season && $0.number == number }
            guard episode != nil else { return .notListed }
        }
        switch play.state {
        case .finished:
            return .keep(WatchEntry(playable: play.playable, title: detail.title, episode: episode, position: 0,
                                    duration: local?.duration ?? 0, watched: true, at: play.at, release: local?.release))
        case .left(let part, let runtime):
            let duration = (local?.duration ?? 0) > 0 ? local?.duration ?? 0 : runtime ?? 0
            switch ResumePoint.verdict(position: part * duration, duration: duration) {
            case .tooEarly:
                return .noPlace
            case .resume(let position):
                return .keep(WatchEntry(playable: play.playable, title: detail.title, episode: episode, position: position,
                                        duration: duration, watched: false, at: play.at, release: local?.release))
            case .watched:
                return .keep(WatchEntry(playable: play.playable, title: detail.title, episode: episode, position: 0,
                                        duration: duration, watched: true, at: play.at, release: local?.release))
            }
        }
    }
}
