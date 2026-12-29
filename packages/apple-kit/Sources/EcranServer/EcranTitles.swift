import Domain
import Foundation
import Networking

// What an Ecran server's catalogue says of a title, as the contract
// writes it (its `title`), and the title's pictures, which are addresses
// of the server's own.

/// `title`: everything the catalogue says of a film or a series. Every
/// word in it is somebody else's text that the server held to a line of
/// a length; what is not as the contract says is no answer.
struct TitleWire: Decodable {
    enum Kind: String, Decodable { case movie, series }
    struct IDs: Decodable { let imdb: String }

    struct EpisodeWire: Decodable {
        let number: Int
        let name: String?
        let words: String?
        let aired: String?
        let minutes: Int?
        let picture: Bool
    }

    struct SeasonWire: Decodable {
        let number: Int
        let episodes: [EpisodeWire]
    }

    let kind: Kind
    let ids: IDs
    let name: String
    let year: Int?
    let until: Int?
    let words: String?
    let minutes: Int?
    let rating: Double?
    let genres: [String]?
    let cast: [String]?
    let directors: [String]?
    let writers: [String]?
    let released: String?
    let countries: [String]?
    let pictures: [String]
    let seasons: [SeasonWire]?

    static let mostEpisodes = 5000

    /// Whether the answer is as the contract says it.
    var holds: Bool {
        let years = { (year: Int?) in year.map { (1870...2999).contains($0) } ?? true }
        let lists = [(genres, 8), (cast, 12), (directors, 12), (writers, 12), (countries, 8)]
        let episodes = (seasons ?? []).flatMap(\.episodes)
        return ids.imdb.isAnIMDbID && name.isALine(of: 200) && years(year) && years(until) && (words?.isALine(of: 2000) ?? true)
            && (minutes.map { (1...6000).contains($0) } ?? true) && (rating.map { $0 > 0 && $0 <= 10 } ?? true)
            && lists.allSatisfy { list, most in (list ?? []).count <= most && (list ?? []).allSatisfy { $0.isALine(of: 80) } }
            && (released.map { Self.day($0) != nil } ?? true)
            && pictures.count <= 3 && pictures.allSatisfy { TitlePicture(rawValue: $0) != nil }
            && (seasons ?? []).count <= 200 && (seasons ?? []).allSatisfy { (0...9999).contains($0.number) }
            && episodes.count <= Self.mostEpisodes
            && episodes.allSatisfy {
                (1...99999).contains($0.number) && ($0.name?.isALine(of: 200) ?? true) && ($0.words?.isALine(of: 2000) ?? true)
                    && ($0.aired.map { Self.day($0) != nil } ?? true) && ($0.minutes.map { (1...6000).contains($0) } ?? true)
            }
    }

    /// A day as the contract writes one, `2006-01-02`, at its beginning
    /// in UTC.
    static func day(_ text: String) -> Date? {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard text.utf8.count == 10, parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    /// In the app's words; `pictures` says where each picture is asked for.
    func detail(asked: Title, pictures: EcranTitles) -> TitleDetail? {
        guard holds, ids.imdb == asked.id, (kind == .movie) == (asked.kind == .film) else { return nil }
        let has = { (which: TitlePicture) in self.pictures.contains(which.rawValue) ? pictures.picture(which, of: ids.imdb) : nil }
        // "1994", or "1994–2004"; a series that goes on is "1994–".
        var years = year.map(String.init)
        if kind == .series, let year { years = "\(year)–\(until.map(String.init) ?? "")" }
        let title = Title(id: ids.imdb, kind: asked.kind, name: name, year: years, poster: has(.poster), backdrop: has(.wide), logo: has(.logo),
                          overview: words, rating: rating.map { String(format: "%.1f", $0) }, genres: genres ?? [])
        let episodes = (seasons ?? []).flatMap { season in
            season.episodes.map { episode in
                Episode(seriesID: ids.imdb, season: season.number, number: episode.number, name: episode.name, overview: episode.words,
                        aired: episode.aired.flatMap(Self.day),
                        still: episode.picture ? pictures.picture(ofEpisode: episode.number, season: season.number, of: ids.imdb) : nil)
            }
        }
        return TitleDetail(title: title, overview: words, runtime: minutes.map { "\($0) min" }, rating: title.rating, genres: genres ?? [],
                           backdrop: title.backdrop, cast: cast ?? [], directors: directors ?? [], writers: writers ?? [],
                           released: released.flatMap(Self.day), country: (countries ?? []).isEmpty ? nil : (countries ?? []).joined(separator: ", "),
                           episodes: episodes)
    }
}

/// An Ecran server's catalogue, asked with the device's credential.
struct EcranTitles: TitleKeeping {
    let ask: ServerAsk
    let language: AppLanguage

    /// How long a title's words are waited for: the server may be asking
    /// its own source for a series season by season.
    static let patience: TimeInterval = 30
    /// The most a picture is, as the server hands one over.
    static let pictureMost = 2 << 20

    func detail(of title: Title) async throws -> TitleDetail {
        guard title.id.isAnIMDbID else { throw Failure("That title has no id of the catalogue's.", .unreadable, from: .server) }
        let kind = title.kind == .film ? "movie" : "series"
        do {
            let said: TitleWire = try await ask.send("GET", "/v1/titles/\(title.id)?kind=\(kind)&language=\(language.rawValue)", timeout: Self.patience)
            guard let detail = said.detail(asked: title, pictures: self) else { throw HTTPError.unreadable }
            return detail
        } catch let refusal as ServerAsk.Refusal where refusal.status == 404 && refusal.word == "no-catalogue" {
            throw NoCatalogue()
        } catch {
            throw Failure.server(error)
        }
    }

    func picture(_ which: TitlePicture, of id: String) -> URL? {
        guard id.isAnIMDbID else { return nil }
        // A name drawn as artwork is in a language.
        return ask.address.url("/v1/pictures/\(id)/\(which.rawValue)" + (which == .logo ? "?language=\(language.rawValue)" : ""))
    }

    func picture(ofEpisode episode: Int, season: Int, of id: String) -> URL? {
        guard id.isAnIMDbID, (0...9999).contains(season), (1...99999).contains(episode) else { return nil }
        return ask.address.url("/v1/pictures/\(id)/\(season)/\(episode)")
    }

    func isOwn(_ address: URL) -> Bool {
        guard let base = ask.address.url("/v1/pictures/") else { return false }
        return address.scheme == base.scheme && address.host == base.host && address.port == base.port && address.path.hasPrefix(base.path)
    }

    func bytes(at address: URL) async -> Data? {
        guard isOwn(address) else { return nil }
        let picture = try? await ask.picture(at: address, timeout: Self.patience)
        guard let picture, picture.count <= Self.pictureMost else { return nil }
        return picture
    }
}
