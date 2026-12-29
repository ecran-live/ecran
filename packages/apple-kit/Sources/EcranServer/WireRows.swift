import Domain
import Foundation

/// `rows`: what the server has for an app's first screen.
struct RowsAnswer: Decodable {
    struct Row: Decodable {
        let id: String
        let name: String
        let titles: [RowTitle]

        enum CodingKeys: CodingKey { case id, name, titles }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            name = try container.decode(String.self, forKey: .name)
            titles = try container.decode([RowTitle].self, forKey: .titles)
            guard Self.isARowsName(id), name.isALine(of: 60), titles.count <= 100 else {
                throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "a row that is not as the contract says"))
            }
        }

        /// `media/new`: its plugin's name, a slash, and the plugin's own for it.
        private static func isARowsName(_ id: String) -> Bool {
            let parts = id.split(separator: "/", omittingEmptySubsequences: false).map { Array($0.utf8) }
            guard parts.count == 2, (2...32).contains(parts[0].count), (1...32).contains(parts[1].count) else { return false }
            let small = { (c: UInt8) in (0x61...0x7a).contains(c) }, digit = { (c: UInt8) in (0x30...0x39).contains(c) }
            return small(parts[0][0]) && (small(parts[1][0]) || digit(parts[1][0])) && parts.joined().allSatisfy { small($0) || digit($0) || $0 == 0x2d }
        }
    }

    struct RowTitle: Decodable {
        enum Kind: String, Decodable { case movie, series }
        struct IDs: Decodable { let imdb: String }
        let kind: Kind
        let imdb: String
        let name: String?
        let year: Int?
        let here: Bool?

        enum CodingKeys: CodingKey { case kind, ids, name, year, here, season, episode }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            kind = try container.decode(Kind.self, forKey: .kind)
            imdb = try container.decode(IDs.self, forKey: .ids).imdb
            name = try container.decodeIfPresent(String.self, forKey: .name)
            year = try container.decodeIfPresent(Int.self, forKey: .year)
            here = try container.decodeIfPresent(Bool.self, forKey: .here)
            guard imdb.isAnIMDbID, name?.isALine(of: 200) ?? true, year.map({ (1870...2999).contains($0) }) ?? true,
                  !container.contains(.season), !container.contains(.episode) else {
                throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "a title that is not as the contract says"))
            }
        }
    }

    let rows: [Row]
    let partial: Bool

    /// In the app's words. A title is in a row once, and a row in the
    /// answer once, whoever says it twice.
    var serverRows: ServerRows {
        var seen = Set<String>()
        return ServerRows(rows.filter { seen.insert($0.id).inserted }.map { row in
            var titles = Set<String>()
            let once = row.titles.filter { titles.insert($0.imdb).inserted }
            return ServerRow(id: row.id, name: row.name, titles: once.map {
                Title(id: $0.imdb, kind: $0.kind == .movie ? .film : .series, name: $0.name ?? "", year: $0.year.map { String($0) })
            }, notHere: Set(once.filter { $0.here == false }.map(\.imdb)), isTheCollection: row.id == "collection/new")
        }, isPartial: partial)
    }
}

/// The server's rows for the home page: `GET /v1/rows`.
struct EcranRowSource: RowSource {
    let ask: ServerAsk
    /// As for versions: a plugin is given 50 seconds by the server.
    var timeout: TimeInterval = 65

    func rows() async throws -> ServerRows {
        do {
            let answer: RowsAnswer = try await ask.send("GET", "/v1/rows", timeout: timeout)
            return answer.serverRows
        } catch {
            throw Failure.server(error)
        }
    }
}

extension String {
    /// One line of text, of that many characters at the most.
    func isALine(of most: Int) -> Bool {
        !isEmpty && unicodeScalars.count <= most && !unicodeScalars.contains {
            $0.value < 0x20 || (0x7f...0x9f).contains($0.value) || $0.value == 0x2028 || $0.value == 0x2029
        }
    }

    /// `tt` and seven to ten digits.
    var isAnIMDbID: Bool {
        let digits = dropFirst(2).utf8
        return hasPrefix("tt") && (7...10).contains(digits.count) && digits.allSatisfy { (0x30...0x39).contains($0) }
    }
}
