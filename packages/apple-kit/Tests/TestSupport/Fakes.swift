import Domain
import Foundation

/// A catalogue made of closures. It names a page's rows itself, as a
/// server's does: none, unless `onShelves` says which.
public struct FakeCatalogue: Catalogue {
    public var onSearch: @Sendable (String) async throws -> SearchResults
    public var onDetail: @Sendable (Title) async throws -> TitleDetail
    public var onShelf: @Sendable (ShelfQuery) async throws -> [Title]
    public var onShelves: @Sendable (ShelfPage) async throws -> [ShelfQuery]

    public init(onSearch: @escaping @Sendable (String) async throws -> SearchResults = { _ in SearchResults(series: [], films: []) },
                onDetail: @escaping @Sendable (Title) async throws -> TitleDetail = { TitleDetail(title: $0) },
                onShelf: @escaping @Sendable (ShelfQuery) async throws -> [Title] = { _ in [] },
                onShelves: @escaping @Sendable (ShelfPage) async throws -> [ShelfQuery] = { _ in [] }) {
        self.onSearch = onSearch
        self.onDetail = onDetail
        self.onShelf = onShelf
        self.onShelves = onShelves
    }

    public func search(_ query: String) async throws -> SearchResults { try await onSearch(query) }
    public func detail(of title: Title) async throws -> TitleDetail { try await onDetail(title) }
    public func titles(on shelf: ShelfQuery) async throws -> [Title] { try await onShelf(shelf) }
    public func shelves(of page: ShelfPage) async throws -> [ShelfQuery] { try await onShelves(page) }
}

public extension FakeCatalogue {
    /// The same catalogue, naming these rows for every page it is asked of.
    func naming(_ rows: [ShelfQuery]) -> FakeCatalogue {
        var named = self
        named.onShelves = { _ in rows }
        return named
    }

    /// A row as a server's catalogue names it: the popular titles of one kind.
    static func popular(_ kind: Title.Kind) -> ShelfQuery {
        ShelfQuery(named: kind == .series ? "series-popular" : "movies-popular", kind: kind, order: .popular)
    }
}

public extension FakeNext {
    /// A server that says there is to go on with what a history holds of
    /// plays that were left: each title's last play where that was left
    /// at a second, the one left last first. A test's stand-in for what
    /// a server reads from the places it keeps; it finds no next episode.
    static func left(in history: any WatchHistory) -> FakeNext {
        FakeNext(continuing: {
            var seen = Set<String>()
            return history.entries().compactMap { entry in
                guard let title = entry.title, seen.insert(title.id).inserted, !entry.watched, entry.position > 0 else { return nil }
                return ContinuingLine(title: title, episode: entry.episode, why: .left(position: entry.position, duration: entry.duration))
            }
        })
    }
}

public extension FakeNext {
    /// A server that says an episode is followed by the one after it in
    /// a catalogue's order: the next of its season, else the first of the
    /// next one; nothing follows the last, and the specials lead nowhere.
    /// A test's stand-in for a server's own reading of its catalogue.
    static func following(in catalogue: any Catalogue) -> FakeNext {
        FakeNext(next: { title, after in
            guard let after, after.season != 0, let detail = try? await catalogue.detail(of: title) else { return nil }
            let proper = detail.seasons.filter { !$0.isSpecials }
            let later = proper.first { $0.number == after.season }?.episodes.first { $0.number > after.number }
                ?? proper.first { $0.number > after.season }?.episodes.first
            return later.map { NextPlay(why: .next, episode: ($0.season, $0.number)) }
        })
    }
}

/// The charts as a closure answers them; with none given, a server
/// that has no such lists.
public struct FakeCharts: ChartSource {
    public var onChart: @Sendable (Chart) async throws -> ChartTitles

    public init(onChart: @escaping @Sendable (Chart) async throws -> ChartTitles = { _ in
        throw Failure("The server answered HTTP 404.", .status(404), from: .server)
    }) {
        self.onChart = onChart
    }

    public func titles(of chart: Chart) async throws -> ChartTitles { try await onChart(chart) }
}

/// The server's own rows, as a closure answers them; it counts the askings.
public final class FakeRows: RowSource, @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    private let onRows: @Sendable () async throws -> ServerRows

    public init(onRows: @escaping @Sendable () async throws -> ServerRows) { self.onRows = onRows }

    public var asked: Int { lock.withLock { count } }
    public func rows() async throws -> ServerRows {
        lock.withLock { count += 1 }
        return try await onRows()
    }
}

/// What a title leads to, as a closure answers it; with none given, a
/// server that knows nothing of any title. It keeps which titles were
/// asked about.
public final class FakeRelated: RelatedSource, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [String] = []
    private let onRelated: @Sendable (Title) async throws -> RelatedTitles?

    public init(onRelated: @escaping @Sendable (Title) async throws -> RelatedTitles? = { _ in nil }) {
        self.onRelated = onRelated
    }

    public var asked: [String] {
        lock.withLock { kept }
    }

    public func related(to title: Title) async throws -> RelatedTitles? {
        lock.withLock { kept.append(title.id) }
        return try await onRelated(title)
    }
}

/// What the server knows of the titles waited for, as a closure
/// answers it; it keeps which titles each asking named.
public final class FakeReleases: ReleaseSource, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [[String]] = []
    private let onHere: @Sendable ([String]) async throws -> [String: Bool]

    public init(onHere: @escaping @Sendable ([String]) async throws -> [String: Bool] = { _ in [:] }) {
        self.onHere = onHere
    }

    public var asked: [[String]] {
        lock.withLock { kept }
    }

    public func here(_ titleIDs: [String]) async throws -> [String: Bool] {
        lock.withLock { kept.append(titleIDs) }
        return try await onHere(titleIDs)
    }
}

public struct FakeStreamSource: StreamSource {
    public var onRows: @Sendable (Playable) async throws -> [StreamRow]

    public init(onRows: @escaping @Sendable (Playable) async throws -> [StreamRow]) {
        self.onRows = onRows
    }

    public func rows(for playable: Playable) async throws -> [StreamRow] { try await onRows(playable) }
}

/// Keeps the server in memory; `refuses` makes every save fail, as a
/// Keychain that says no.
public final class MemoryServerLinkStore: ServerLinkStore, @unchecked Sendable {
    private let lock = NSLock()
    private var link: ServerLink?
    private let refuses: Bool

    public init(holding link: ServerLink? = nil, refuses: Bool = false) {
        self.link = link
        self.refuses = refuses
    }

    public func load() -> ServerLink? {
        lock.withLock { link }
    }

    @discardableResult
    public func save(_ link: ServerLink?) -> Bool {
        guard !refuses else { return false }
        lock.withLock { self.link = link }
        return true
    }
}

/// Keeps what it was given, in order: what a fake was asked for.
public final class Recorder<Element: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [Element] = []

    public init() {}

    public func add(_ element: Element) {
        lock.withLock { kept.append(element) }
    }

    public var all: [Element] {
        lock.withLock { kept }
    }
}

/// Collects what was logged, and counts calls for the tests that need to.
public final class RecordingLog: EventLog, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [String] = []

    public init() {}

    public var lines: [String] {
        lock.withLock { kept }
    }

    public func note(_ text: String) {
        lock.withLock { kept.append(text) }
    }
}

/// A count that closures on any thread may bump.
public final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    public init() {}

    public var value: Int {
        lock.withLock { count }
    }

    @discardableResult
    public func bump() -> Int {
        lock.withLock {
            count += 1
            return count
        }
    }
}

/// Names a file for every title that names a trailer, and keeps what it
/// was told ahead (`prepare`): which trailers, and whether somebody was
/// looking.
public final class RecordingTrailers: TrailerSource, @unchecked Sendable {
    public struct Told: Equatable, Sendable {
        public let trailers: [String]
        public let soon: Bool

        public init(_ trailers: [String], soon: Bool) {
            self.trailers = trailers
            self.soon = soon
        }
    }

    private let lock = NSLock()
    private var kept: [Told] = []

    public init() {}

    public var told: [Told] {
        lock.withLock { kept }
    }

    public func trailer(of title: Title) -> Trailer? {
        title.trailer.flatMap { URL(string: "https://server.test/e1.secret-token/trailer/\($0).mp4") }
            .map { Trailer(titleID: title.id, file: $0) }
    }

    public func prepare(_ titles: [Title], soon: Bool) async {
        lock.withLock { kept.append(Told(titles.compactMap(\.trailer), soon: soon)) }
    }
}


/// What was left for the Apple TV's home screen, kept in memory.
public final class MemoryTopShelf: TopShelfStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: TopShelf?
    private var all: [TopShelf] = []

    public init() {}

    /// Every row that was left, in order; one that was there already is not left again.
    public var left: [TopShelf] { lock.withLock { all } }

    public func shelf() -> TopShelf? { lock.withLock { kept } }

    @discardableResult
    public func leave(_ shelf: TopShelf) -> Bool {
        lock.withLock {
            guard kept != shelf else { return false }
            kept = shelf
            all.append(shelf)
            return true
        }
    }
}

/// A server with three words of its own: for a row that comes from
/// elsewhere, for a sound that is not the original's, and for one
/// refusal.
public struct ServerPhrasesFake: ServerPhrases {
    public init() {}

    public func delivery(of row: StreamRow) -> String? {
        row.delivery == .elsewhere ? "By another way" : nil
    }

    public func sound(of row: StreamRow) -> String? {
        row.dubbed ? "In another sound" : nil
    }

    public func failure(_ sentence: String) -> String? {
        sentence.contains("the server says no") ? "The server says no to this version." : nil
    }
}

/// What a press does, as a server would say it: each question answered
/// by what the test set, and what was asked remembered.
public final class FakeNext: NextKeeping, @unchecked Sendable {
    public struct Asked: Equatable, Sendable {
        public let what: String
        public let profile: String

        public init(what: String, profile: String) {
            self.what = what
            self.profile = profile
        }
    }

    private let lock = NSLock()
    private var lines: @Sendable () async throws -> [ContinuingLine]
    private var play: @Sendable (Title, Episode?) async throws -> NextPlay?
    private var finished: @Sendable () async throws -> [Title]
    private var kept: [Asked] = []

    public init(continuing: @escaping @Sendable () async throws -> [ContinuingLine] = { [] },
                next: @escaping @Sendable (Title, Episode?) async throws -> NextPlay? = { _, _ in nil },
                watched: @escaping @Sendable () async throws -> [Title] = { [] }) {
        lines = continuing
        play = next
        finished = watched
    }

    /// What was asked, in its order: "continuing", "next tt0108778",
    /// "next tt0108778 after 1:2", "watched".
    public var asked: [Asked] { lock.withLock { kept } }

    public func says(continuing: @escaping @Sendable () async throws -> [ContinuingLine]) { lock.withLock { lines = continuing } }
    public func says(next: @escaping @Sendable (Title, Episode?) async throws -> NextPlay?) { lock.withLock { play = next } }
    public func says(watched: @escaping @Sendable () async throws -> [Title]) { lock.withLock { finished = watched } }

    public func continuing(of profile: String) async throws -> [ContinuingLine] {
        let answer = lock.withLock {
            kept.append(Asked(what: "continuing", profile: profile))
            return lines
        }
        return try await answer()
    }

    public func next(of title: Title, after episode: Episode?, for profile: String) async throws -> NextPlay? {
        let answer = lock.withLock {
            kept.append(Asked(what: "next \(title.id)" + (episode.map { " after \($0.id)" } ?? ""), profile: profile))
            return play
        }
        return try await answer(title, episode)
    }

    public func watched(of profile: String) async throws -> [Title] {
        let answer = lock.withLock {
            kept.append(Asked(what: "watched", profile: profile))
            return finished
        }
        return try await answer()
    }
}
