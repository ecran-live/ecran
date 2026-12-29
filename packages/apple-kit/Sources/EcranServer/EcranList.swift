import Domain
import Foundation

// A profile's list, as the contract writes it: its `list-line`, `list` and
// `list-told`.

/// `list-line`: one film or series, on the list or taken off it, and how
/// long ago. No moment of a clock is on the wire.
struct ListLineWire: Codable, Equatable {
    struct Title: Codable, Equatable {
        struct IDs: Codable, Equatable { let imdb: String }
        let kind: String
        let ids: IDs

        enum CodingKeys: CodingKey { case kind, ids, season, episode }

        init(kind: String, ids: IDs) {
            (self.kind, self.ids) = (kind, ids)
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            kind = try container.decode(String.self, forKey: .kind)
            ids = try container.decode(IDs.self, forKey: .ids)
            // A list holds a film or a series whole, never an episode.
            guard !container.contains(.season), !container.contains(.episode) else {
                throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "an episode is on no list"))
            }
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(kind, forKey: .kind)
            try container.encode(ids, forKey: .ids)
        }
    }

    let title: Title
    let state: String
    let ago: Int

    /// Nil for what the contract has no line for: another id than IMDb's.
    init?(_ line: ListLine, now: Date) {
        guard line.titleID.isAnIMDbID else { return nil }
        title = Title(kind: line.kind == .series ? "series" : "movie", ids: .init(imdb: line.titleID))
        state = line.state == .on ? "on" : "off"
        // Whole seconds, and never of the future.
        ago = min(PlaceWire.longestAgo, max(0, Int(now.timeIntervalSince(line.at).rounded())))
    }

    /// Nil for a line that is not as the contract says.
    func line(now: Date) -> ListLine? {
        guard title.ids.imdb.isAnIMDbID, (0...PlaceWire.longestAgo).contains(ago) else { return nil }
        let kind: Domain.Title.Kind
        switch title.kind {
        case "movie": kind = .film
        case "series": kind = .series
        default: return nil
        }
        let said: ListLine.State
        switch state {
        case "on": said = .on
        case "off": said = .off
        default: return nil
        }
        return ListLine(titleID: title.ids.imdb, kind: kind, state: said, at: now.addingTimeInterval(-Double(ago)))
    }
}

/// `list-told`.
struct ListTold: Encodable {
    let lines: [ListLineWire]
}

/// `list`.
struct ListAnswer: Decodable {
    static let most = 300

    let lines: [ListLineWire]
    let mark: String
    let whole: Bool

    enum CodingKeys: CodingKey { case lines, mark, whole }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        lines = try container.decode([ListLineWire].self, forKey: .lines)
        mark = try container.decode(String.self, forKey: .mark)
        // Said only where it is so.
        let said = try container.decodeIfPresent(Bool.self, forKey: .whole)
        whole = said ?? false
        guard lines.count <= Self.most, EcranStandings.isAMark(mark), said != false else {
            throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "a list that is not as the contract says"))
        }
    }
}

/// A profile's list on an Ecran server: `POST` and
/// `GET /v1/profiles/{profile}/list`.
struct EcranList: ListKeeping {
    /// How many lines the contract takes at once.
    static let atOnce = 20

    let ask: ServerAsk
    let server: String
    var now: @Sendable () -> Date = { Date() }
    /// The server answers these from its own files.
    var timeout: TimeInterval = 15

    var atOnce: Int { Self.atOnce }

    func keeps(_ titleID: String) -> Bool { titleID.isAnIMDbID }

    func tell(_ lines: [ListLine], of profile: String) async throws {
        let moment = now()
        let said = lines.compactMap { ListLineWire($0, now: moment) }
        // What the contract has no line for is told to nobody.
        guard !said.isEmpty else { return }
        do {
            // What is no id of the contract's is in no address.
            guard Profile.isAnID(profile), said.count <= Self.atOnce else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            try await ask.tell("/v1/profiles/\(profile)/list", ListTold(lines: said), timeout: timeout)
        } catch {
            throw EcranStandings.refusal(error)
        }
    }

    func changed(since mark: String?, of profile: String) async throws -> ListChanged {
        do {
            guard Profile.isAnID(profile) else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            // A mark is said back as it came; what is none is not said.
            let since = mark.flatMap { EcranStandings.isAMark($0) ? "?since=\($0)" : nil } ?? ""
            let answer: ListAnswer = try await ask.send("GET", "/v1/profiles/\(profile)/list\(since)", timeout: timeout)
            let moment = now()
            let lines = try answer.lines.map { wire in
                guard let line = wire.line(now: moment) else { throw EcranStandings.Unreadable() }
                return line
            }
            return ListChanged(lines: lines, mark: answer.mark, whole: answer.whole)
        } catch is EcranStandings.Unreadable {
            throw Failure.server(ServerAsk.Refusal(status: 200, word: nil))
        } catch {
            throw EcranStandings.refusal(error)
        }
    }
}
