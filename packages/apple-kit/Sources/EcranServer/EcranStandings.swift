import Domain
import Foundation

// Where a profile's films and episodes stand, as the contract writes it:
// its `place`, `places` and `places-told`.

/// `place`: one film or episode, how it stands, and how long ago. No
/// moment of a clock is on the wire: this device says how long ago by its
/// own clock, and reads how long ago into its own.
struct PlaceWire: Codable, Equatable {
    struct Title: Codable, Equatable {
        struct IDs: Codable, Equatable { let imdb: String }
        let kind: String
        let ids: IDs
        let season: Int?
        let episode: Int?

        /// Nil for what the contract has no title for: another id than
        /// IMDb's, a season or an episode outside its bounds.
        init?(_ playable: Playable) {
            guard let asked = VersionsAsk(playable)?.title else { return nil }
            (kind, ids, season, episode) = (asked.kind, IDs(imdb: asked.ids.imdb), asked.season, asked.episode)
        }

        var playable: Playable? {
            guard ids.imdb.isAnIMDbID else { return nil }
            switch (kind, season, episode) {
            case ("movie", nil, nil):
                return .film(titleID: ids.imdb)
            case ("series", let season?, let episode?) where (0...9999).contains(season) && (1...99999).contains(episode):
                return .episode(seriesID: ids.imdb, season: season, number: episode)
            default:
                return nil
            }
        }
    }

    /// The longest a film or an episode is taken to be, and the longest
    /// ago a place may be said to have been left, in seconds.
    static let longest = 172_800.0
    static let longestAgo = 315_360_000

    let title: Title
    let state: String
    let position: Double?
    let duration: Double?
    let ago: Int
    /// Said where it is so, and not at all otherwise: this device plays
    /// it itself.
    let here: Bool?

    /// Nil for what the contract has no place for.
    init?(_ standing: Standing, now: Date) {
        guard let title = Title(standing.playable) else { return nil }
        self.title = title
        // Whole seconds, and never of the future.
        ago = min(Self.longestAgo, max(0, Int(now.timeIntervalSince(standing.at).rounded())))
        switch standing.state {
        case .left(let position, let duration):
            guard position > 0, duration > 0, position <= duration, duration <= Self.longest else { return nil }
            (state, self.position, self.duration, here) = ("left", position, duration, standing.here ? true : nil)
        case .watched(let duration):
            (state, position, here) = ("watched", nil, standing.here ? true : nil)
            self.duration = duration.flatMap { $0 > 0 && $0 <= Self.longest ? $0 : nil }
        case .forgotten:
            // Nobody plays what was forgotten.
            (state, position, duration, here) = ("forgotten", nil, nil, nil)
        }
    }

    /// Nil for a place that is not as the contract says.
    func standing(now: Date) -> Standing? {
        // "here" is said where it is so, and not at all otherwise.
        guard let playable = title.playable, (0...Self.longestAgo).contains(ago), here != false else { return nil }
        let at = now.addingTimeInterval(-Double(ago))
        let here = here == true
        switch (state, position, duration) {
        case ("left", let position?, let duration?) where position > 0 && position <= duration && duration <= Self.longest:
            return Standing(playable: playable, state: .left(position: position, duration: duration), at: at, here: here)
        case ("watched", nil, nil):
            return Standing(playable: playable, state: .watched(duration: nil), at: at, here: here)
        case ("watched", nil, let duration?) where duration > 0 && duration <= Self.longest:
            return Standing(playable: playable, state: .watched(duration: duration), at: at, here: here)
        case ("forgotten", nil, nil) where !here:
            return Standing(playable: playable, state: .forgotten, at: at)
        default:
            return nil
        }
    }
}

/// `places-told`.
struct PlacesTold: Encodable {
    let places: [PlaceWire]
}

/// `places`.
struct PlacesAnswer: Decodable {
    static let most = 500

    let places: [PlaceWire]
    let mark: String
    let whole: Bool

    enum CodingKeys: CodingKey { case places, mark, whole }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        places = try container.decode([PlaceWire].self, forKey: .places)
        mark = try container.decode(String.self, forKey: .mark)
        // Said only where it is so.
        let said = try container.decodeIfPresent(Bool.self, forKey: .whole)
        whole = said ?? false
        guard places.count <= Self.most, EcranStandings.isAMark(mark), said != false else {
            throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "places that are not as the contract says"))
        }
    }
}

/// Where the films and episodes of a profile stand on an Ecran server:
/// `POST` and `GET /v1/profiles/{profile}/places`.
struct EcranStandings: StandingKeeping {
    /// How many places the contract takes at once.
    static let atOnce = 20

    let ask: ServerAsk
    let server: String
    var now: @Sendable () -> Date = { Date() }
    /// The server answers these from its own files.
    var timeout: TimeInterval = 15

    var atOnce: Int { Self.atOnce }

    func keeps(_ playable: Playable) -> Bool { PlaceWire.Title(playable) != nil }

    func tell(_ standings: [Standing], of profile: String) async throws {
        let moment = now()
        let places = standings.compactMap { PlaceWire($0, now: moment) }
        // What the contract has no place for is told to nobody.
        guard !places.isEmpty else { return }
        do {
            // What is no id of the contract's is in no address.
            guard Profile.isAnID(profile), places.count <= Self.atOnce else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            try await ask.tell("/v1/profiles/\(profile)/places", PlacesTold(places: places), timeout: timeout)
        } catch {
            throw Self.refusal(error)
        }
    }

    func changed(since mark: String?, of profile: String) async throws -> StandingsChanged {
        do {
            guard Profile.isAnID(profile) else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            // A mark is said back as it came; what is none is not said.
            let since = mark.flatMap { Self.isAMark($0) ? "?since=\($0)" : nil } ?? ""
            let answer: PlacesAnswer = try await ask.send("GET", "/v1/profiles/\(profile)/places\(since)", timeout: timeout)
            let moment = now()
            let standings = try answer.places.map { place in
                // A server never says where something plays: that is a
                // device's word.
                guard let standing = place.standing(now: moment), !standing.here else { throw Unreadable() }
                return standing
            }
            return StandingsChanged(standings: standings, mark: answer.mark, whole: answer.whole)
        } catch is Unreadable {
            throw Failure.server(ServerAsk.Refusal(status: 200, word: nil))
        } catch {
            throw Self.refusal(error)
        }
    }

    /// Something in an answer that is none of the contract's: a place, a
    /// line of a list, a choice.
    struct Unreadable: Error {}

    /// Why a server did not take, or give, what it keeps of a profile.
    static func refusal(_ error: any Error) -> any Error {
        switch error {
        case let refusal as ServerAsk.Refusal where refusal.status == 429 && refusal.word == "busy":
            return StandingRefusal.busy
        case let refusal as ServerAsk.Refusal where refusal.status == 404 && refusal.word == "not-found":
            return StandingRefusal.noSuchProfile
        default:
            return Failure.server(error)
        }
    }

    /// Whether a word has the shape of a mark: a few small letters, digits
    /// and dashes.
    static func isAMark(_ mark: String) -> Bool {
        (1...64).contains(mark.utf8.count) && mark.utf8.allSatisfy { (0x61...0x7A).contains($0) || (0x30...0x39).contains($0) || $0 == 0x2D }
    }
}
