import Domain
import Foundation
import Networking

// The rows of an Ecran server's catalogue to browse, which the contract
// calls shelves, and what its search finds: `shelves`, `shelf`,
// `search-ask` and `search`. In the app a shelf is a row (`ShelfQuery`)
// that carries the server's own word for it.

/// The server's own word for a shelf: a small letter, then small letters,
/// digits and dashes, 2 to 64 in all. It is put into an address, and so
/// held before it is.
func isAShelfID(_ id: String) -> Bool {
    let bytes = Array(id.utf8)
    let small = { (c: UInt8) in (0x61...0x7a).contains(c) }
    guard (2...64).contains(bytes.count), small(bytes[0]) else { return false }
    return bytes.allSatisfy { small($0) || (0x30...0x39).contains($0) || $0 == 0x2d }
}

/// `shelves`: which shelves a page has, top to bottom.
struct ShelvesWire: Decodable {
    struct Named: Decodable {
        enum Kind: String, Decodable { case movie, series }

        let id: String
        let kind: Kind
        let order: String
        let genre: String?
        let anime: Bool?
        let year: Int?

        /// One of the contract's words for an order or a genre: a small
        /// letter, then small letters and dashes, 2 to 32 in all.
        private static func isAWord(_ word: String) -> Bool {
            let bytes = Array(word.utf8)
            let small = { (c: UInt8) in (0x61...0x7a).contains(c) }
            return (2...32).contains(bytes.count) && small(bytes[0]) && bytes.allSatisfy { small($0) || $0 == 0x2d }
        }

        var holds: Bool {
            isAShelfID(id) && Self.isAWord(order) && (genre.map(Self.isAWord) ?? true) && (year.map { (1870...2999).contains($0) } ?? true)
        }

        /// The genres version 1 of the contract says, each under the name
        /// the app's words know it by. A series' two are the source's own
        /// filing, which has no "Action" and no "Sci-Fi" for a series.
        static let genres = [
            "action": "Action", "adventure": "Adventure", "animation": "Animation", "comedy": "Comedy", "crime": "Crime",
            "documentary": "Documentary", "drama": "Drama", "family": "Family", "horror": "Horror", "mystery": "Mystery",
            "romance": "Romance", "science-fiction": "Sci-Fi", "thriller": "Thriller",
            "action-adventure": "Action & Adventure", "scifi-fantasy": "Sci-Fi & Fantasy",
        ]

        /// As a row of the app's; nil for a shelf whose order or genre is
        /// a word the app does not know, which the contract says may come
        /// and is left out.
        var row: ShelfQuery? {
            let ranked: ShelfQuery.Order
            switch (order, year) {
            case ("popular", _): ranked = .popular
            case ("top-rated", _): ranked = .topRated
            case ("trending", _): ranked = .trending
            case ("new", let year?): ranked = .new(year: year)
            default: return nil
            }
            var named: String?
            if let genre {
                guard let known = Self.genres[genre] else { return nil }
                named = known
            }
            return ShelfQuery(named: id, kind: kind == .movie ? .film : .series, order: ranked, genre: named, anime: anime ?? false)
        }
    }

    let shelves: [Named]

    static let most = 40

    /// Whether the answer is as the contract says it.
    var holds: Bool { shelves.count <= Self.most && shelves.allSatisfy(\.holds) }

    /// The page's rows, top to bottom; a shelf said twice is a row once.
    var rows: [ShelfQuery] {
        var seen = Set<String>()
        return shelves.filter { seen.insert($0.id).inserted }.compactMap(\.row)
    }
}

/// One title of a shelf, or of what a search found: its ids, and words
/// to draw it by. Every word in it is somebody else's text that the
/// server held to a line of a length.
struct ShelfTitleWire: Decodable {
    enum Kind: String, Decodable { case movie, series }
    struct IDs: Decodable { let imdb: String }
    /// Anything at all: for a member that must not be there.
    struct Anything: Decodable {
        init(from decoder: any Decoder) throws {}
    }

    let kind: Kind
    let ids: IDs
    let name: String
    let year: Int?
    let words: String?
    let rating: Double?
    let pictures: [String]
    /// A shelf holds titles: an episode's numbers are no part of one.
    let season: Anything?
    let episode: Anything?

    /// The pictures a shelf says of: a title's name as artwork is not
    /// among them.
    static let said: Set<String> = [TitlePicture.poster.rawValue, TitlePicture.wide.rawValue]

    var holds: Bool {
        ids.imdb.isAnIMDbID && name.isALine(of: 200) && (year.map { (1870...2999).contains($0) } ?? true)
            && (words?.isALine(of: 2000) ?? true) && (rating.map { $0 > 0 && $0 <= 10 } ?? true)
            && pictures.count <= 2 && Set(pictures).count == pictures.count && pictures.allSatisfy(Self.said.contains)
            && season == nil && episode == nil
    }

    /// In the app's words: its poster and its wide picture where the
    /// shelf says there are such, each an address of the server's own.
    /// Whether it has its name as artwork the shelf does not say: that
    /// picture is asked for, and the server says where it has none.
    func title(pictures: EcranTitles) -> Title {
        let has = { (which: TitlePicture) in self.pictures.contains(which.rawValue) ? pictures.picture(which, of: ids.imdb) : nil }
        return Title(id: ids.imdb, kind: kind == .movie ? .film : .series, name: name, year: year.map { String($0) },
                     poster: has(.poster), backdrop: has(.wide), logo: pictures.picture(.logo, of: ids.imdb), overview: words,
                     rating: rating.map { String(format: "%.1f", $0) })
    }

    static let most = 40

    /// A list of them as the contract says it: so many, each as it says.
    static func hold(_ titles: [ShelfTitleWire]) -> Bool {
        titles.count <= most && titles.allSatisfy(\.holds)
    }

    /// In the app's words, a title once, whoever says it twice.
    static func titles(_ said: [ShelfTitleWire], pictures: EcranTitles) -> [Title] {
        var seen = Set<String>()
        return said.filter { seen.insert($0.ids.imdb).inserted }.map { $0.title(pictures: pictures) }
    }
}

/// `shelf`: the titles of one shelf, in its order.
struct ShelfWire: Decodable {
    let id: String
    let titles: [ShelfTitleWire]

    var holds: Bool { isAShelfID(id) && ShelfTitleWire.hold(titles) }
}

/// `search-ask`: what somebody typed, and the language the app speaks.
struct SearchAskWire: Encodable {
    let words: String
    let language: String

    /// What was typed as the contract takes it: one line of 2 to 100
    /// characters. Nil for anything else, which is sent to nobody and is
    /// not cut to fit: half of what was typed is another search.
    static func words(_ typed: String) -> String? {
        typed.isALine(of: 100) && typed.unicodeScalars.count >= 2 ? typed : nil
    }
}

/// `search`: the series and the films the catalogue found.
struct SearchWire: Decodable {
    let series: [ShelfTitleWire]
    let movies: [ShelfTitleWire]

    var holds: Bool { ShelfTitleWire.hold(series) && ShelfTitleWire.hold(movies) }
}

extension EcranTitles {
    /// The page's word in the contract.
    private static func word(of page: ShelfPage) -> String {
        switch page {
        case .home: return "home"
        case .series: return "series"
        case .films: return "movies"
        case .anime: return "anime"
        }
    }

    func shelves(of page: ShelfPage) async throws -> [ShelfQuery] {
        try await asked {
            let said: ShelvesWire = try await ask.send("GET", "/v1/shelves?page=\(Self.word(of: page))", timeout: Self.patience)
            guard said.holds else { throw HTTPError.unreadable }
            return said.rows
        }
    }

    func titles(onShelf id: String) async throws -> [Title] {
        guard isAShelfID(id) else { throw Failure("That row has no word of the server's.", .rowNotAskable, from: .server) }
        return try await asked {
            let said: ShelfWire = try await ask.send("GET", "/v1/shelves/\(id)?language=\(language.rawValue)", timeout: Self.patience)
            guard said.holds, said.id == id else { throw HTTPError.unreadable }
            return ShelfTitleWire.titles(said.titles, pictures: self)
        }
    }

    func search(_ words: String) async throws -> SearchResults {
        // What the server would refuse finds nothing, and is not sent.
        guard let typed = SearchAskWire.words(words) else { return SearchResults(series: [], films: []) }
        return try await asked {
            let said: SearchWire = try await ask.send("POST", "/v1/search", SearchAskWire(words: typed, language: language.rawValue), timeout: Self.patience)
            guard said.holds else { throw HTTPError.unreadable }
            return SearchResults(series: ShelfTitleWire.titles(said.series, pictures: self), films: ShelfTitleWire.titles(said.movies, pictures: self))
        }
    }

    /// An ask of the catalogue's: a server that has none says so in its
    /// own word, and everything else is a failure for a screen.
    private func asked<Answer>(_ work: () async throws -> Answer) async throws -> Answer {
        do {
            return try await work()
        } catch let refusal as ServerAsk.Refusal where refusal.status == 404 && refusal.word == "no-catalogue" {
            throw NoCatalogue()
        } catch {
            throw Failure.server(error)
        }
    }
}
