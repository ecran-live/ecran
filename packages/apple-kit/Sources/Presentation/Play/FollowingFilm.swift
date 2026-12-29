import Domain
import Foundation

/// The film a film's end suggests: the next one of its
/// collection for whoever is watching (`NextFilm`), with the film that
/// plays counted as the one they finished last. Only one that has
/// something to play is suggested; one that is still to come out, or
/// that the server found nothing of, is not, and neither is a later
/// film in its place.
///
/// The server is asked what the film leads to, which it keeps for a
/// week and asks nobody for; a title's page asked the
/// same, so the answer is mostly at hand.
enum FollowingFilm {
    struct Suggestion: Equatable, Sendable {
        let intent: PlayIntent
        /// "The Avengers Collection"; empty where its keeper gave none.
        let collection: String
    }

    enum Outcome: Equatable, Sendable {
        case follows(Suggestion)
        /// The film is of no collection, or nothing of it follows.
        case nothing
        /// The one that follows has nothing to play yet.
        case notHere(Title)
    }

    static func after(_ request: PlaybackRequest, related: any RelatedSource, history: any WatchHistory, now: Date) async -> Outcome {
        guard request.episode == nil, let title = request.title, title.kind == .film,
              let leadsTo = try? await related.related(to: title), let collection = leadsTo.collection else { return .nothing }
        var finished = NextFilm.finished(of: collection.films, in: history)
        finished[title.id] = now
        guard let next = NextFilm.next(in: collection.films, finished: finished) else { return .nothing }
        if leadsTo.notHere.contains(next.id) { return .notHere(next) }
        return .follows(Suggestion(intent: PlayIntent(title: next), collection: collection.name))
    }
}
