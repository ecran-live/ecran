import Domain
import Foundation
import Networking

/// The watch history shared with Trakt, straight from
/// the app: the server is told nothing of it.
///
/// The app is one registered with Trakt by whoever runs this build,
/// named by its client id, which is no secret: Trakt asks for none in
/// the sign-in by code. Signing in is on `auth.trakt.tv`, everything
/// else on `api.trakt.tv`.
///
/// **An episode is told by Trakt's own id for it**, asked for by the
/// series' IMDb id with the season's and the episode's numbers. Where
/// Trakt has no such episode (its numbering is not always the
/// catalogue's) nothing is told: `Failure.Reason.notKnownThere`.
///
/// **What counts as finished is the app's rule, not Trakt's**: a play
/// left before its credits is told as left wherever it stands (Trakt
/// keeps the place and marks nothing), and one played to its credits
/// is told as stopped at no less than `finishedAt` of the whole, above
/// the 80% from which Trakt writes a play into the history.
public struct TraktSharing: HistorySharing {
    static let auth = "https://auth.trakt.tv"
    static let api = "https://api.trakt.tv"
    /// What the sign-in by code names where a web app would name its page.
    static let noPage = "urn:ietf:wg:oauth:2.0:oob"
    /// A finished play is told as at least this much of the whole.
    static let finishedAt = 0.9
    /// How many plays are asked for at once, and how many times.
    static let page = 100
    static let pages = 5

    private let clientID: String
    private let exchange: any HTTPExchange
    private let timeout: TimeInterval
    private let now: @Sendable () -> Date

    public init(clientID: String, exchange: any HTTPExchange, timeout: TimeInterval = 15, now: @escaping @Sendable () -> Date = { Date() }) {
        self.clientID = clientID
        self.exchange = exchange
        self.timeout = timeout
        self.now = now
    }

    // MARK: signing in

    public func signInCode() async throws -> SignInCode {
        let answer = try await send("POST", "\(Self.auth)/oauth/device/code", body: ["client_id": clientID])
        // Nobody is signed in yet: a refusal here is of the app itself.
        if answer.status == 401 || answer.status == 403 {
            throw Failure("Trakt does not know the app this build was registered as.", .appNotKnown, from: .sharing)
        }
        guard answer.status == 200 else { throw Failure.trakt(.status(answer.status)) }
        let code = try read(TraktWire.Code.self, from: answer)
        guard let address = URL(string: code.verification_url), !code.user_code.isEmpty, !code.device_code.isEmpty else {
            throw Failure.trakt(.unreadable)
        }
        return SignInCode(secret: code.device_code, code: code.user_code, address: address,
                          expires: now().addingTimeInterval(Double(code.expires_in)), every: Double(max(1, code.interval)))
    }

    public func signIn(with code: SignInCode) async throws -> SignInStep {
        let answer = try await send("POST", "\(Self.auth)/oauth/device/token", body: ["code": code.secret, "client_id": clientID])
        switch answer.status {
        case 200: return .signedIn(pass(from: try read(TraktWire.Token.self, from: answer)))
        case 400: return .waiting
        case 429: return .slowDown
        case 418: return .refused
        case 404, 409, 410: return .expired
        default: throw Failure.trakt(.status(answer.status))
        }
    }

    public func renew(_ pass: SharingPass) async throws -> SharingPass {
        let answer = try await send("POST", "\(Self.auth)/oauth/token",
                                    body: ["refresh_token": pass.renewal, "client_id": clientID, "grant_type": "refresh_token",
                                           "redirect_uri": Self.noPage])
        switch answer.status {
        case 200: return self.pass(from: try read(TraktWire.Token.self, from: answer))
        case 400, 401, 403: throw Failure.trakt(status: 401)
        default: throw Failure.trakt(.status(answer.status))
        }
    }

    public func signOut(_ pass: SharingPass) async {
        _ = try? await send("POST", "\(Self.auth)/oauth/revoke", body: ["token": pass.access, "client_id": clientID])
    }

    public func accountName(_ pass: SharingPass) async throws -> String {
        let answer = try await send("GET", "\(Self.api)/users/settings", pass: pass)
        guard answer.status == 200 else { throw Failure.trakt(status: answer.status) }
        let user = try read(TraktWire.Settings.self, from: answer).user
        return [user.username, user.name].compactMap { $0 }.first { !$0.isEmpty } ?? ""
    }

    private func pass(from token: TraktWire.Token) -> SharingPass {
        let made = token.created_at.map { Date(timeIntervalSince1970: Double($0)) } ?? now()
        return SharingPass(access: token.access_token, renewal: token.refresh_token, expires: made.addingTimeInterval(Double(token.expires_in)))
    }

    // MARK: telling

    public func tell(_ moment: SharedMoment, of play: SharedPlay, pass: SharingPass) async throws {
        var body = TraktWire.Scrobble(progress: Self.percent(of: play, at: moment))
        switch play.playable {
        case .film(let titleID):
            guard Title.isServable(id: titleID) else { throw Failure.trakt(status: 404) }
            body.movie = TraktWire.Movie(title: play.title.name.isEmpty ? nil : play.title.name, year: TraktWire.year(play.title.year),
                                         ids: TraktWire.IDs(imdb: titleID))
        case .episode(let seriesID, let season, let number):
            guard Title.isServable(id: seriesID) else { throw Failure.trakt(status: 404) }
            body.episode = TraktWire.Episode(ids: TraktWire.IDs(trakt: try await episodeID(of: seriesID, season: season, number: number, pass: pass)))
        }
        let path: String
        switch moment {
        case .playing: path = "start"
        case .left: path = "pause"
        case .finished: path = "stop"
        }
        let answer = try await send("POST", "\(Self.api)/scrobble/\(path)", json: body, pass: pass)
        switch answer.status {
        // 409: told already, a moment ago. 422: too little of it played for Trakt to keep.
        case 200, 201, 409, 422: return
        default: throw Failure.trakt(status: answer.status)
        }
    }

    /// 0 to 100, as Trakt counts.
    static func percent(of play: SharedPlay, at moment: SharedMoment) -> Double {
        let part = moment == .finished ? max(play.part, finishedAt) : play.part
        return (part * 1000).rounded() / 10
    }

    private func episodeID(of seriesID: String, season: Int, number: Int, pass: SharingPass) async throws -> Int {
        let answer = try await send("GET", "\(Self.api)/shows/\(seriesID)/seasons/\(season)/episodes/\(number)", pass: pass)
        guard answer.status == 200 else { throw Failure.trakt(status: answer.status) }
        guard let id = try read(TraktWire.Episode.self, from: answer).ids?.trakt else { throw Failure.trakt(status: 404) }
        return id
    }

    public func tell(finished plays: [UntoldFinish], pass: SharingPass) async throws {
        var films: [TraktWire.HistoryAdd.Film] = []
        var series: [String: [Int: [TraktWire.HistoryAdd.Series.Season.Part]]] = [:]
        for play in plays {
            let at = TraktWire.text(play.at)
            switch play.playable {
            case .film(let titleID):
                guard Title.isServable(id: titleID) else { continue }
                films.append(.init(ids: TraktWire.IDs(imdb: titleID), watched_at: at))
            case .episode(let seriesID, let season, let number):
                guard Title.isServable(id: seriesID) else { continue }
                series[seriesID, default: [:]][season, default: []].append(.init(number: number, watched_at: at))
            }
        }
        guard !films.isEmpty || !series.isEmpty else { return }
        let shows = series.keys.sorted().map { id in
            TraktWire.HistoryAdd.Series(ids: TraktWire.IDs(imdb: id), seasons: (series[id] ?? [:]).keys.sorted().map { season in
                .init(number: season, episodes: series[id]?[season] ?? [])
            })
        }
        let answer = try await send("POST", "\(Self.api)/sync/history", json: TraktWire.HistoryAdd(movies: films, shows: shows), pass: pass)
        guard answer.status == 200 || answer.status == 201 else { throw Failure.trakt(status: answer.status) }
    }

    // MARK: reading back

    public func marks(pass: SharingPass) async throws -> SharingMarks {
        let answer = try await send("GET", "\(Self.api)/sync/last_activities", pass: pass)
        guard answer.status == 200 else { throw Failure.trakt(status: answer.status) }
        let activities = try read(TraktWire.Activities.self, from: answer)
        let kinds = [activities.movies, activities.episodes].compactMap { $0 }
        return SharingMarks(finished: kinds.compactMap { TraktWire.date($0.watched_at) }.max(),
                            left: kinds.compactMap { TraktWire.date($0.paused_at) }.max())
    }

    public func finished(since: Date?, pass: SharingPass) async throws -> [PlayedElsewhere] {
        var plays: [PlayedElsewhere] = []
        // The newest hundred where nothing was read yet; everything
        // after `since` otherwise, a few pages at the most.
        for page in 1...(since == nil ? 1 : Self.pages) {
            var address = "\(Self.api)/sync/history?page=\(page)&limit=\(Self.page)"
            if let since { address += "&start_at=\(TraktWire.text(since))" }
            let answer = try await send("GET", address, pass: pass)
            guard answer.status == 200 else { throw Failure.trakt(status: answer.status) }
            let found = try read([TraktWire.Play].self, from: answer)
            plays += found.compactMap(PlayedElsewhere.init)
            let all = answer.header("X-Pagination-Page-Count").flatMap(Int.init) ?? 1
            if found.count < Self.page || page >= all { break }
        }
        return plays
    }

    public func left(pass: SharingPass) async throws -> [PlayedElsewhere] {
        let answer = try await send("GET", "\(Self.api)/sync/playback?extended=full&limit=\(Self.page)", pass: pass)
        guard answer.status == 200 else { throw Failure.trakt(status: answer.status) }
        return try read([TraktWire.Play].self, from: answer).compactMap(PlayedElsewhere.init)
    }

    // MARK: one request

    private func send(_ method: String, _ address: String, body: [String: String], pass: SharingPass? = nil) async throws -> HTTPAnswer {
        try await send(method, address, json: body, pass: pass)
    }

    private func send(_ method: String, _ address: String, pass: SharingPass) async throws -> HTTPAnswer {
        try await send(method, address, json: String?.none, pass: pass)
    }

    private func send<Body: Encodable>(_ method: String, _ address: String, json body: Body?, pass: SharingPass?) async throws -> HTTPAnswer {
        guard let url = URL(string: address) else { throw Failure.trakt(.unreadable) }
        var headers = ["Content-Type": "application/json", "trakt-api-key": clientID, "trakt-api-version": "2"]
        if let pass { headers["Authorization"] = "Bearer \(pass.access)" }
        do {
            return try await exchange.send(method, url, headers: headers, body: try body.map { try JSONEncoder().encode($0) }, timeout: timeout)
        } catch let error as HTTPError {
            throw Failure.trakt(error)
        }
    }

    private func read<T: Decodable>(_ type: T.Type, from answer: HTTPAnswer) throws -> T {
        do {
            return try answer.json(type)
        } catch {
            throw Failure.trakt(.unreadable)
        }
    }
}
