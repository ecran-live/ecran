import Domain
import Foundation
import Observation
import Phrasebook

/// The page of what whoever is watching has finished:
/// the films in one row and the series in another, the one finished
/// last first. A press opens a title's page, from where it plays
/// again. Opened from its tile on the home page.
///
/// **The page is the server's answer**: what it said last is there as
/// the page opens, and the page asks again. A server that says none of
/// it leaves the page with nothing: the app works none of it out.
@MainActor
@Observable
public final class WatchedModel {
    /// "Watched", or "Watched by Ana" where the Apple TV has more than
    /// one profile.
    public let heading: String
    public private(set) var watched: WatchedTitles
    /// The server has answered, this time or before.
    public private(set) var isSettled = false

    private let history: any WatchHistory
    private let next: NextTogether?
    private let log: any EventLog
    private let phrases: Phrasebook
    private var said: String?

    /// `history`: this device's own, for the name of a film the
    /// catalogue has none for. `next`: what a press does, as the server
    /// says it; nil where the server says none of it at all.
    public init(history: any WatchHistory, next: NextTogether? = nil, log: any EventLog, viewer: String? = nil,
                phrases: Phrasebook = .english) {
        self.history = history
        self.next = next
        self.log = log
        self.phrases = phrases
        heading = viewer.map(phrases.browse.watched(by:)) ?? phrases.browse.watchedTitles
        watched = next?.watchedAsLastSaid.map { WatchedTitles(said: $0, known: history.entries()) } ?? WatchedTitles()
    }

    /// "2 films, 1 series", under the heading.
    public var summary: String {
        Self.summary(films: watched.films.count, series: watched.series.count, in: phrases)
    }

    static func summary(films: Int, series: Int, in phrases: Phrasebook) -> String {
        let parts = [films == 0 ? nil : phrases.myList.films(films), series == 0 ? nil : phrases.myList.series(series)].compactMap { $0 }
        return parts.joined(separator: ", ")
    }

    /// Read again: when the page appears and at every return to it,
    /// since a play begun from a title's page may have changed it.
    /// Never while a poster of it has the focus on the screen: the
    /// page is under another one then.
    public func refresh() async {
        let found: WatchedTitles
        switch await next?.watched() ?? .saysNone {
        case .said(let titles): found = WatchedTitles(said: titles, known: history.entries())
        case .notNow:
            // The server could not be asked: the page stands as it is.
            isSettled = true
            return
        // A server that says none of it: nothing was finished that a page can show.
        case .saysNone: found = WatchedTitles()
        }
        guard !Task.isCancelled else { return }
        if found != watched { watched = found }
        isSettled = true
        let words = "watched: \(found.films.count) film(s) and \(found.series.count) series finished"
        if said != words {
            said = words
            log.note(words)
        }
    }
}
