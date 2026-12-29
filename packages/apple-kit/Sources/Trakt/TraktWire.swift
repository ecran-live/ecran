import Domain
import Foundation

// Trakt's JSON, as its API gives and takes it (developer.trakt.tv, read
// in December 2026). Nothing outside this target sees these shapes.

enum TraktWire {
    // MARK: signing in

    struct Code: Decodable {
        let device_code: String
        let user_code: String
        let verification_url: String
        let expires_in: Int
        let interval: Int
    }

    struct Token: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_in: Int
        let created_at: Int?
    }

    struct Settings: Decodable {
        struct User: Decodable {
            let username: String?
            let name: String?
        }

        let user: User
    }

    // MARK: what is told and what is read

    struct IDs: Codable {
        var trakt: Int?
        var imdb: String?
    }

    struct Movie: Codable {
        var title: String?
        var year: Int?
        var ids: IDs
        /// Minutes; with `extended=full` only.
        var runtime: Int?
    }

    struct Show: Codable {
        var title: String?
        var ids: IDs
    }

    struct Episode: Codable {
        var season: Int?
        var number: Int?
        var ids: IDs?
        var runtime: Int?
    }

    struct Scrobble: Encodable {
        var movie: Movie?
        var episode: Episode?
        var progress: Double
    }

    /// One play of the account's history, or one place it left.
    struct Play: Decodable {
        let type: String
        let watched_at: String?
        let paused_at: String?
        let progress: Double?
        let movie: Movie?
        let episode: Episode?
        let show: Show?
    }

    struct Activities: Decodable {
        struct Kind: Decodable {
            let watched_at: String?
            let paused_at: String?
        }

        let movies: Kind?
        let episodes: Kind?
    }

    /// Plays added to the history with when they were.
    struct HistoryAdd: Encodable {
        struct Film: Encodable {
            let ids: IDs
            let watched_at: String
        }

        struct Series: Encodable {
            struct Season: Encodable {
                struct Part: Encodable {
                    let number: Int
                    let watched_at: String
                }

                let number: Int
                let episodes: [Part]
            }

            let ids: IDs
            let seasons: [Season]
        }

        let movies: [Film]
        let shows: [Series]
    }

    // MARK: dates

    /// "2026-12-13T17:04:52.000Z", with or without the thousandths.
    static func date(_ text: String?) -> Date? {
        guard let text else { return nil }
        let exact = ISO8601DateFormatter()
        exact.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = exact.date(from: text) { return date }
        return ISO8601DateFormatter().date(from: text)
    }

    static func text(_ date: Date) -> String {
        let exact = ISO8601DateFormatter()
        exact.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return exact.string(from: date)
    }

    /// "2015", or the first year of "1994–2004".
    static func year(_ words: String?) -> Int? {
        guard let digits = words?.prefix(4), digits.count == 4, digits.allSatisfy(\.isNumber) else { return nil }
        return Int(digits)
    }
}

extension PlayedElsewhere {
    /// Nil for what this app could not ask its server for: a film or a
    /// series without an IMDb id, an episode without its numbers.
    init?(_ play: TraktWire.Play) {
        let playable: Playable
        let name: String
        let runtime: Int?
        switch play.type {
        case "movie":
            guard let id = play.movie?.ids.imdb, Title.isServable(id: id) else { return nil }
            (playable, name, runtime) = (.film(titleID: id), play.movie?.title ?? "", play.movie?.runtime)
        case "episode":
            guard let id = play.show?.ids.imdb, Title.isServable(id: id),
                  let season = play.episode?.season, let number = play.episode?.number else { return nil }
            (playable, name, runtime) = (.episode(seriesID: id, season: season, number: number), play.show?.title ?? "", play.episode?.runtime)
        default:
            return nil
        }
        if let at = TraktWire.date(play.watched_at) {
            self.init(playable: playable, name: name, state: .finished, at: at)
        } else if let at = TraktWire.date(play.paused_at), let progress = play.progress {
            self.init(playable: playable, name: name,
                      state: .left(part: min(1, max(0, progress / 100)), runtime: runtime.flatMap { $0 > 0 ? Double($0) * 60 : nil }), at: at)
        } else {
            return nil
        }
    }
}
