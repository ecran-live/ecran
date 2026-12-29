import Domain
import Foundation

/// What plays after an episode: the one the server says follows it, on
/// the release the app would pick for it, in the catalogue's words.
/// Nothing follows a film, the last episode, a file played by its
/// address, or an episode the server says nothing of or cannot be asked
/// about: the app works out no order of its own.
enum NextEpisode {
    static func intent(after request: PlaybackRequest, said: NextTogether?, catalogue: any Catalogue) async -> PlayIntent? {
        guard let said, let title = request.title, let episode = request.episode else { return nil }
        switch await said.next(of: title, after: episode) {
        case .saysNone, .notNow:
            return nil
        case .said(let play):
            guard let place = play?.episode else { return nil }
            let detail = try? await catalogue.detail(of: title)
            let next = detail?.episodes.first { $0.season == place.season && $0.number == place.number }
                ?? Episode(seriesID: title.id, season: place.season, number: place.number)
            return PlayIntent(title: detail?.title ?? title, episode: next)
        }
    }
}
