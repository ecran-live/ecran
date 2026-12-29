import Domain
import Foundation
import Networking

// What a press does, as an Ecran server says it and the contract writes
// it: `continuing`, `next-ask`, `next` and `watched`. Numbers and one
// word of why, with a name and which pictures there are where a line is
// drawn by them; what is not as the contract says is no answer.

/// What a line or a title is drawn by: a name, a year and which pictures
/// the catalogue has. Every word in it is somebody else's text that the
/// server held to a line of a length.
private struct DrawnBy {
    let name: String?
    let year: Int?
    let pictures: [String]

    var holds: Bool {
        (name?.isALine(of: 200) ?? true) && (year.map { (1870...2999).contains($0) } ?? true)
            && pictures.count <= 3 && Set(pictures).count == pictures.count && pictures.allSatisfy { TitlePicture(rawValue: $0) != nil }
    }

    /// In the app's words: without a name where the catalogue says
    /// nothing of it, and each picture that is said an address of the
    /// server's own.
    func title(id: String, kind: Title.Kind, pictures: EcranTitles) -> Title {
        let has = { (which: TitlePicture) in self.pictures.contains(which.rawValue) ? pictures.picture(which, of: id) : nil }
        return Title(id: id, kind: kind, name: name ?? "", year: year.map { String($0) }, poster: has(.poster), backdrop: has(.wide),
                     logo: has(.logo))
    }
}

/// The seconds of a film or an episode that was left, as the contract
/// says them: inside its length, which is two days at the longest.
private func isLeft(at position: Double, of duration: Double) -> Bool {
    position > 0 && position <= duration && duration <= PlaceWire.longest
}

/// `continuing`: what a profile has to go on with.
struct ContinuingWire: Decodable {
    struct Line: Decodable {
        let title: PlaceWire.Title
        let name: String?
        let year: Int?
        let pictures: [String]
        /// Said where it is so, and not at all otherwise: the episode has
        /// a picture of its own.
        let picture: Bool?
        let why: String
        let position: Double?
        let duration: Double?

        /// Nil for a line that is not as the contract says.
        func line(pictures: EcranTitles) -> ContinuingLine? {
            let drawn = DrawnBy(name: name, year: year, pictures: self.pictures)
            guard let playable = title.playable, drawn.holds, picture != false else { return nil }
            let reason: ContinuingLine.Why
            switch (why, position, duration) {
            case ("left", let position?, let duration?) where isLeft(at: position, of: duration):
                reason = .left(position: position, duration: duration)
            case ("next", nil, nil): reason = .next
            case ("new", nil, nil): reason = .new
            default: return nil
            }
            switch playable {
            case .film(let id):
                // Nothing follows a film: it is here because it was left.
                guard case .left = reason else { return nil }
                return ContinuingLine(title: drawn.title(id: id, kind: .film, pictures: pictures), why: reason)
            case .episode(let id, let season, let number):
                let still = picture == true ? pictures.picture(ofEpisode: number, season: season, of: id) : nil
                return ContinuingLine(title: drawn.title(id: id, kind: .series, pictures: pictures),
                                      episode: Episode(seriesID: id, season: season, number: number, still: still), why: reason)
            }
        }
    }

    let lines: [Line]

    static let most = 12
}

/// `next-ask`: a film or a series, to be told what its Play means; with
/// `after`, a series and the episode to be told what follows.
struct NextAskWire: Encodable {
    struct Title: Encodable {
        struct IDs: Encodable { let imdb: String }
        let kind: String
        let ids: IDs
    }

    struct After: Encodable {
        let season: Int
        let episode: Int
    }

    let title: Title
    let after: After?
    let language: String

    /// Nil for what the contract has no ask for: another id than IMDb's,
    /// an episode of a film, a season or an episode outside its bounds.
    init?(_ asked: Domain.Title, after episode: Episode?, language: AppLanguage) {
        guard asked.id.isAnIMDbID else { return nil }
        title = Title(kind: asked.kind == .film ? "movie" : "series", ids: Title.IDs(imdb: asked.id))
        self.language = language.rawValue
        guard let episode else {
            after = nil
            return
        }
        guard asked.kind == .series, (0...9999).contains(episode.season), (1...99999).contains(episode.number) else { return nil }
        after = After(season: episode.season, episode: episode.number)
    }
}

/// `next`: what plays. It has no member at all where nothing plays.
struct NextWire: Decodable {
    let why: String?
    let season: Int?
    let episode: Int?
    let position: Double?
    let duration: Double?

    /// An answer that is none of the contract's.
    struct NotAsTheContractSays: Error {}

    /// Nil where nothing plays. `ofASeries`: what was asked of, which the
    /// answer is held to: a film has no episode and a series plays one.
    func play(ofASeries: Bool) throws -> NextPlay? {
        guard let why else {
            guard season == nil, episode == nil, position == nil, duration == nil else { throw NotAsTheContractSays() }
            return nil
        }
        let reason: NextPlay.Why
        switch (why, position, duration) {
        case ("left", let position?, let duration?) where isLeft(at: position, of: duration):
            reason = .left(position: position, duration: duration)
        case ("next", nil, nil): reason = .next
        case ("first", nil, nil): reason = .first
        case ("again", nil, nil): reason = .again
        default: throw NotAsTheContractSays()
        }
        switch (season, episode) {
        case (nil, nil) where !ofASeries:
            // Nothing follows a film.
            guard reason != .next else { throw NotAsTheContractSays() }
            return NextPlay(why: reason)
        case (let season?, let episode?) where ofASeries && (0...9999).contains(season) && (1...99999).contains(episode):
            return NextPlay(why: reason, episode: (season, episode))
        default:
            throw NotAsTheContractSays()
        }
    }
}

/// `watched`: the films and the series a profile has finished.
struct WatchedWire: Decodable {
    struct Finished: Decodable {
        enum Kind: String, Decodable { case movie, series }
        struct IDs: Decodable { let imdb: String }

        let kind: Kind
        let ids: IDs
        let name: String?
        let year: Int?
        let pictures: [String]
        /// What was finished is a title: an episode's numbers are no part
        /// of one.
        let season: ShelfTitleWire.Anything?
        let episode: ShelfTitleWire.Anything?

        /// Nil for a title that is not as the contract says.
        func title(pictures: EcranTitles) -> Title? {
            let drawn = DrawnBy(name: name, year: year, pictures: self.pictures)
            guard ids.imdb.isAnIMDbID, drawn.holds, season == nil, episode == nil else { return nil }
            return drawn.title(id: ids.imdb, kind: kind == .movie ? .film : .series, pictures: pictures)
        }
    }

    let titles: [Finished]

    static let most = 100
}

/// What a press does on an Ecran server: `GET
/// /v1/profiles/{profile}/continuing`, `POST …/next` and `GET …/watched`.
/// A title somebody watches goes in a request's body and comes in an
/// answer: an address names a profile, and nothing else.
struct EcranNext: NextKeeping {
    let ask: ServerAsk
    /// Where a picture is asked for, and the language a name is asked in.
    let pictures: EcranTitles

    /// How long an answer is waited for: the server may be asking its own
    /// source about the titles that were played last.
    static let patience: TimeInterval = 30

    func continuing(of profile: String) async throws -> [ContinuingLine] {
        try await asked(of: profile) {
            let said: ContinuingWire = try await ask.send("GET", "/v1/profiles/\(profile)/continuing?language=\(pictures.language.rawValue)",
                                                          timeout: Self.patience)
            guard said.lines.count <= ContinuingWire.most else { throw HTTPError.unreadable }
            return try said.lines.map { line in
                guard let line = line.line(pictures: pictures) else { throw HTTPError.unreadable }
                return line
            }
        }
    }

    func next(of title: Title, after episode: Episode?, for profile: String) async throws -> NextPlay? {
        guard let asking = NextAskWire(title, after: episode, language: pictures.language) else {
            throw Failure("That title has no id of the catalogue's.", .unreadable, from: .server)
        }
        do {
            return try await asked(of: profile) {
                let said: NextWire = try await ask.send("POST", "/v1/profiles/\(profile)/next", asking, timeout: Self.patience)
                do {
                    return try said.play(ofASeries: title.kind == .series)
                } catch is NextWire.NotAsTheContractSays {
                    throw HTTPError.unreadable
                }
            }
        } catch StandingRefusal.noSuchProfile {
            // "not-found" is a profile that is none, or a series the
            // catalogue knows nothing of: the two are not told apart, and
            // who watches is not asked again for a title's sake.
            throw Failure.server(ServerAsk.Refusal(status: 404, word: "not-found"))
        }
    }

    func watched(of profile: String) async throws -> [Title] {
        try await asked(of: profile) {
            let said: WatchedWire = try await ask.send("GET", "/v1/profiles/\(profile)/watched?language=\(pictures.language.rawValue)",
                                                       timeout: Self.patience)
            guard said.titles.count <= WatchedWire.most else { throw HTTPError.unreadable }
            // A title once, whoever says it twice.
            var seen = Set<String>()
            return try said.titles.compactMap { finished in
                guard let title = finished.title(pictures: pictures) else { throw HTTPError.unreadable }
                return seen.insert(title.id).inserted ? title : nil
            }
        }
    }

    /// An ask of a profile's: what is no id of the contract's is in no
    /// address; a server with no catalogue says so in its own word, and so
    /// does one that has no such profile, or was asked too much by a guest.
    private func asked<Answer>(of profile: String, _ work: () async throws -> Answer) async throws -> Answer {
        do {
            guard Profile.isAnID(profile) else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            return try await work()
        } catch let refusal as ServerAsk.Refusal where refusal.status == 404 && refusal.word == "no-catalogue" {
            throw NoCatalogue()
        } catch let refusal as ServerAsk.Refusal where refusal.status == 404 && refusal.word == "not-found" {
            throw StandingRefusal.noSuchProfile
        } catch let refusal as ServerAsk.Refusal where refusal.status == 429 && refusal.word == "busy" {
            throw StandingRefusal.busy
        } catch {
            throw Failure.server(error)
        }
    }
}
