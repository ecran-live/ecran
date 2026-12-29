import Foundation

/// Which film of a collection comes next for whoever is watching:
/// the one that follows the film they finished last, in the
/// collection's own order, which is the order the films came out in.
/// One they have finished already is passed over. Nil where they have
/// finished none of the collection, or nothing follows.
///
/// It is the film the collection's row marks "Next", and the one a
/// film's end suggests. Whether it has anything to play is not asked
/// here.
public enum NextFilm {
    /// `finished`: when each film that was played to its credits was,
    /// by its id.
    public static func next(in films: [Title], finished: [String: Date]) -> Title? {
        let last = films.indices.filter { finished[films[$0].id] != nil }
            .max { finished[films[$0].id]! < finished[films[$1].id]! }
        guard let last else { return nil }
        return films[(last + 1)...].first { finished[$0.id] == nil }
    }

    /// The same from a history: the films' own entries.
    public static func next(in films: [Title], history: any WatchHistory) -> Title? {
        next(in: films, finished: finished(of: films, in: history))
    }

    /// When each of these films was finished, for the ones that were.
    public static func finished(of films: [Title], in history: any WatchHistory) -> [String: Date] {
        var finished: [String: Date] = [:]
        for film in films {
            guard let entry = history.entry(of: .film(titleID: film.id)), entry.watched else { continue }
            finished[film.id] = entry.at
        }
        return finished
    }
}
