import Domain
import Foundation
import Observation
import Phrasebook

/// A page to browse: rows of titles from the catalogue under a large
/// preview of whichever one the focus is on. The home page leads with
/// what there is to go on watching; then, on every page, "My List": the
/// titles whoever is watching put aside (on the Series and Films pages,
/// those of that kind).
///
/// A row is asked for when it first comes into view, and once. A row
/// that fails or comes back empty is left out; the page only says that
/// something is wrong when it has nothing at all to show. A chart's row
/// that is on the page is asked for again at every return to the page
/// (`refreshCharts`): its source keeps its lists and gives one at once,
/// so the row may have come from a list that was since made anew.
///
/// The rows are the catalogue's own, and the charts': what is watched
/// now on each streaming service, which the server keeps
/// (`ChartSource`).
///
/// Which rows the catalogue has is the catalogue's to say: the page asks
/// once (`lookForShelves`), lists none of the catalogue's until it was
/// answered, and words each row by what the catalogue says it is. The
/// app lists none of its own: where the server has no catalogue, the
/// page says so in one sentence (`problem`, or `notice` under what else
/// it has), and the home page has the server's own rows.
///
/// The home page has the services as one row of tiles under "Continue
/// watching" (`services`), each opening the service's own page, which
/// is a browse page too (`BrowsePage.service`); and under the tiles
/// and the list up to three rows of the titles like what whoever is
/// watching finished last ("Because you watched …", `BecauseYouWatched`),
/// which it makes itself at every return, and never under the focus.
///
/// A server may bring rows of its own (`RowSource`): its collection
/// stands under "Continue watching" (`collection`), the others lead the
/// rows of posters. They name titles and nothing more, so a title's
/// picture is asked of the catalogue when its card comes onto the
/// screen (`describe`), and for no card that does not.
@MainActor
@Observable
public final class BrowseModel {
    /// What the top of the page shows: the title under the focus.
    public struct Preview: Equatable, Sendable {
        public let title: Title
        /// For a "Continue watching" card: "S10 · E1 · 19 min left".
        public let caption: String?
        /// The card is a chart's and has nothing to play yet.
        public let notHere: Bool
        /// The focus is on a streaming service's tile: the preview is
        /// of the service, and `title` is the first of what is trending
        /// there, whose picture stands behind it.
        public let service: ServiceTile?
        /// The focus is on the tile of what was finished: the preview
        /// is of that page, and `title` is the one finished last.
        public let watched: WatchedTile?
        /// The focus is on the tile of the plays' history: the preview is
        /// of that page, and `title` is whatever stood there before, whose
        /// picture stays behind it.
        public let history: Bool

        public init(title: Title, caption: String?, notHere: Bool = false, service: ServiceTile? = nil, watched: WatchedTile? = nil, history: Bool = false) {
            self.title = title
            self.caption = caption
            self.notHere = notHere
            self.service = service
            self.watched = watched
            self.history = history
        }

        /// The tile of what was finished, as the preview shows it.
        public init(of tile: WatchedTile) {
            self.init(title: tile.leads[0], caption: nil, watched: tile)
        }

        /// A service's tile, as the preview shows it.
        public init(of tile: ServiceTile) {
            self.init(title: tile.leads[0], caption: nil, service: tile)
        }

        /// The title whose trailer may play in the large picture: none
        /// while the preview is of a service.
        public var trailerTitle: Title? { service == nil && watched == nil && !history ? title : nil }
    }

    public let page: BrowsePage
    /// The page's rows of posters, top to bottom: on the home page the
    /// rows of its own making first ("Because you watched …"), which
    /// come and go with what was watched.
    public private(set) var shelves: [Shelf]
    /// The server's own collection, the home page's row of it; nil while
    /// the server has none, or has not said.
    public private(set) var collection: Shelf?
    /// The streaming services' tiles, in their order: the home page's,
    /// each of a service that has a list. Empty until they were asked for.
    public private(set) var services: [ServiceTile] = []
    /// The tile of what whoever is watching has finished, the last of
    /// that row; nil while nothing was.
    public private(set) var watched: WatchedTile?
    /// The home page has the tile of the plays' history, after the one of
    /// what was finished: where the server keeps one.
    public let hasHistoryTile: Bool
    /// That tile's card among the page's cards.
    public static let historyCard = BrowseCard(row: .services, titleID: "history")
    /// The row of tiles has something to show.
    public var hasTiles: Bool { !services.isEmpty || watched != nil || hasHistoryTile }
    /// "Continue watching", or "Continue watching for Ana" where the
    /// Apple TV has more than one profile.
    public let continueHeading: String
    /// "My List", or "Ana's List".
    public let listHeading: String
    /// "Here now", or "Here now for Ana".
    public let arrivedHeading: String
    public private(set) var rows: [ShelfQuery: Loadable<[Title]>] = [:]
    public private(set) var continuing: [ContinueItem] = []
    /// The series whose card to go on with says "New episode", as the
    /// home page's row was last said.
    private var newSeries: Set<String> = []
    /// What is on the list, the one added last first.
    public private(set) var listed: [Title] = []
    /// What somebody waited for and came, not looked at yet: the row
    /// the home page leads with while it holds anything.
    public private(set) var arrived: [Title] = []
    /// Per chart's row, which of its titles have nothing to play yet:
    /// their posters are dimmed. It changes with the row and never
    /// apart from it.
    public private(set) var dimmed: [ShelfQuery: Set<String>] = [:]
    public private(set) var preview: Preview?

    private let catalogue: any Catalogue
    private let charts: (any ChartSource)?
    private let related: (any RelatedSource)?
    private let serversRows: (any RowSource)?
    private let history: any WatchHistory
    private let list: any MyList
    private let waitList: (any WaitList)?
    private let arrivals: Arrivals?
    /// What a press does, as the server says it; nil where the server
    /// says none of it at all, and the history is read by the app's rules.
    private let next: NextTogether?
    /// How many times the server was asked what there is to go on with:
    /// the answer to the last asking is the one that is drawn.
    @ObservationIgnored private var asksOfContinuing = 0
    private let missing: MissingTitles?
    private let topShelf: (any TopShelfStore)?
    /// The history was read at least once: until then the page does not
    /// know whether there is anything to go on with.
    private var continuingWasRead = false
    private let trailers: (any TrailerSource)?
    private let log: any EventLog
    private let phrases: Phrasebook
    /// The rows' headings for the log, which is English.
    private var logNames: [ShelfQuery: String]
    /// The catalogue is still to say which rows the page has: until it
    /// has, the page lists none of the catalogue's.
    private var awaitsShelves: Bool
    @ObservationIgnored private var asksShelves = false
    /// Why the catalogue could not be asked which rows the page has.
    private var shelvesFailure: String?
    /// The catalogue was asked which rows there are, and the server has
    /// none to ask.
    private var hasNoCatalogue = false
    /// The services were asked for once: until then the page does not
    /// know whether it has any.
    private var servicesWereAsked = false
    @ObservationIgnored private var asksServices = false
    /// The titles the "Because you watched …" rows were last made
    /// from, by their ids; nil before they were made once without a
    /// failure, so that the next return makes them again.
    @ObservationIgnored private var becauseFor: [String]?
    @ObservationIgnored private var fromServer = RowsFromServer()
    @ObservationIgnored private var asksRows = false
    /// The server's own rows were asked for and answered, or could not
    /// be: the home page knows whether it has any.
    private var rowsWereRead = false
    /// What the catalogue said of the titles of the server's rows, and
    /// which of them it is being asked of, or does not know.
    @ObservationIgnored private var described: [String: Title] = [:]
    @ObservationIgnored private var describing: Set<String> = []
    @ObservationIgnored private var unknown: Set<String> = []
    /// Those rows were made at least once: until then the page does
    /// not know whether it has any.
    private var becauseWasMade = false
    @ObservationIgnored private var makesBecause = false
    /// Somebody moved the focus: the preview is theirs from then on.
    @ObservationIgnored private var previewIsChosen = false
    /// The charts' rows are being asked for again: a second return meanwhile asks nothing.
    @ObservationIgnored private var refreshesCharts = false
    /// What became of telling the server which trailers a row needs: the tests wait on it.
    @ObservationIgnored private(set) var preparing: Task<Void, Never>?

    /// How many of a row's titles, from its first, have their trailers
    /// kept ready: the ones on the screen before the row is moved along.
    public static let rowKeepsReady = 6

    /// `viewer`: whose history and list these are, where there is more
    /// than one. `charts`: where the charts' rows come from; nil: from
    /// nowhere, and they are left out. `waitList`: what whoever is
    /// watching asked to be told of, with `arrivals` to find out what
    /// came; nil: the page has no such row. `missing`: where the pages
    /// of the titles learn what the charts said has nothing to play.
    /// `topShelf`: where the home page leaves a row for the
    /// Apple TV's own home screen; nil: nowhere.
    /// `trailers`: where the rows' trailers are kept ready; nil: nowhere.
    /// `related`: where the titles like one that was watched come
    /// from; nil: the home page has no such rows. `serversRows`: the rows
    /// the server brings to the home page; nil: none. `keepsAHistory`:
    /// the server keeps the plays of its people, and the home page has
    /// the tile that opens their page. `next`: what a press does, as the
    /// server says it: where it says, "Continue watching" and the tile of
    /// what was finished are its answers, and nothing is worked out here.
    public init(page: BrowsePage, catalogue: any Catalogue, charts: (any ChartSource)? = nil,
                related: (any RelatedSource)? = nil, serversRows: (any RowSource)? = nil,
                history: any WatchHistory, list: any MyList,
                waitList: (any WaitList)? = nil, arrivals: Arrivals? = nil,
                next: NextTogether? = nil,
                missing: MissingTitles? = nil, topShelf: (any TopShelfStore)? = nil,
                trailers: (any TrailerSource)? = nil, log: any EventLog,
                viewer: String? = nil, phrases: Phrasebook = .english, keepsAHistory: Bool = false) {
        self.page = page
        hasHistoryTile = keepsAHistory && page == .home
        self.trailers = trailers
        self.phrases = phrases
        continueHeading = viewer.map(phrases.browse.continueWatching(for:)) ?? phrases.browse.continueWatching
        listHeading = viewer.map(phrases.browse.list(of:)) ?? phrases.browse.myList
        arrivedHeading = viewer.map(phrases.browse.hereNow(for:)) ?? phrases.browse.hereNow
        self.catalogue = catalogue
        self.charts = charts
        self.related = related
        self.serversRows = page == .home ? serversRows : nil
        self.history = history
        self.list = list
        self.waitList = waitList
        self.arrivals = arrivals
        self.next = next
        self.missing = missing
        self.topShelf = topShelf
        self.log = log
        // The catalogue's rows come once the catalogue named them.
        awaitsShelves = BrowseLayout.asked(for: page) != nil
        let first = BrowseLayout.chartRows(for: page)
        shelves = BrowseLayout.worded(first, in: phrases.browse)
        logNames = Dictionary(BrowseLayout.worded(first).map { ($0.query, $0.name) }, uniquingKeysWith: { first, _ in first })
        listed = Self.titles(of: list, on: page)
        arrived = page == .home ? waitList?.arrived() ?? [] : []
    }

    // MARK: what the page shows

    /// The rows worth drawing: those still to come, and those that came
    /// with something in them.
    public var visibleShelves: [Shelf] {
        shelves.filter { shelf in
            switch rows[shelf.query] {
            case nil, .idle?, .loading?: return true
            case .loaded(let titles)?: return !titles.isEmpty
            case .failed?: return false
            }
        }
    }

    public func titles(on shelf: Shelf) -> [Title]? {
        rows[shelf.query]?.value
    }

    /// The page has nothing at all to show, and why: the catalogue could
    /// not say which rows there are (a server with no catalogue: the one
    /// sentence that says what its owner does), or every row that was
    /// asked for failed. Nil while anything is there or still to come.
    public var problem: String? {
        guard arrived.isEmpty, continuing.isEmpty, collection == nil, !hasTiles, listed.isEmpty, visibleShelves.isEmpty else { return nil }
        // The home page's rows are the server's own: it says that there
        // is no catalogue only once it knows that it has none of those.
        if hasNoCatalogue { return page == .home && serversRows != nil && !rowsWereRead ? nil : phrases.failures.noCatalogueWhatToDo }
        if let shelvesFailure { return shelvesFailure }
        // No row was asked for: the page waits, unless the catalogue was
        // asked and named none.
        guard !rows.isEmpty else { return shelves.isEmpty && !awaitsShelves ? phrases.browse.catalogueHasNothing : nil }
        // The catalogue's reason before a chart's: a page is never
        // bare for want of its charts alone.
        for shelf in shelves.filter({ $0.query.chart == nil }) + shelves.filter({ $0.query.chart != nil }) {
            if case .failed(let why)? = rows[shelf.query] { return why }
        }
        return phrases.browse.catalogueHasNothing
    }

    /// Under what the page has, where it has something and the catalogue
    /// could still not say which rows there are: on the pages that are
    /// the catalogue's to fill (Series, Films, Anime), the reason. Nil on
    /// the home page, whose rows are the server's own, and where
    /// `problem` says it already.
    public var notice: String? {
        guard page != .home, problem == nil else { return nil }
        return hasNoCatalogue ? phrases.failures.noCatalogueYet : shelvesFailure
    }

    /// What `problem` is a problem of, over it: that the server has no
    /// catalogue, or that the catalogue could not be reached.
    public var problemHeadline: String {
        hasNoCatalogue ? phrases.failures.noCatalogue : phrases.browse.catalogueNotReached
    }

    // MARK: loading

    /// Which rows the catalogue has for this page, asked once, when the
    /// page first shows: the catalogue says, and each row is worded by
    /// what it says it is; one the app has no words for is left out.
    /// They stand under the rows that are there already. A catalogue
    /// that could not be asked, or a server that has none, is asked
    /// again at `retry()`, and at the page's next showing.
    public func lookForShelves() async {
        guard awaitsShelves, !asksShelves, let asked = BrowseLayout.asked(for: page) else { return }
        asksShelves = true
        defer { asksShelves = false }
        var exact: String?
        // Nil: the server has no catalogue to name any.
        let outcome = await Loadable.outcome(in: phrases.failures, exactly: { exact = $0 }) { [catalogue] () -> [ShelfQuery]? in
            do {
                return try await catalogue.shelves(of: asked)
            } catch is NoCatalogue {
                return nil
            }
        }
        switch outcome {
        case .loaded(nil):
            // Asked again when the page next shows: its owner may have
            // given the server a key since.
            shelvesFailure = nil
            if !hasNoCatalogue {
                hasNoCatalogue = true
                log.note("\(Self.name(page)): the server has no catalogue to name any rows")
            }
        case .loaded(let named?):
            hasNoCatalogue = false
            let its = BrowseLayout.rows(named: named, on: page)
            let known = Set(shelves.map(\.query))
            let new = its.filter { !known.contains($0.query) }
            for shelf in BrowseLayout.worded(new) { logNames[shelf.query] = shelf.name }
            shelves += BrowseLayout.worded(new, in: phrases.browse)
            awaitsShelves = false
            shelvesFailure = nil
            log.note("\(Self.name(page)): the catalogue names \(named.count) row(s), \(new.count) with words here")
            leaveTopShelf()
        case .failed(let why):
            shelvesFailure = why
            log.note("\(Self.name(page)): the catalogue could not be asked which rows there are: \(exact ?? why)")
        case nil, .idle, .loading:
            break
        }
    }

    /// When the row first comes into view.
    public func load(_ shelf: Shelf) async {
        // A row of the page's own making comes with its titles.
        guard rows[shelf.query] == nil, !shelf.query.isLikeAnother, !shelf.query.isTheServers else { return }
        rows[shelf.query] = .loading
        var exact: String?
        let listed = Recorder<ChartTitles>()
        let outcome = await Loadable.outcome(in: phrases.failures, exactly: { exact = $0 }) { [catalogue, charts] in
            guard let chart = shelf.query.chart else { return try await catalogue.titles(on: shelf.query) }
            guard let charts else { throw Failure("Nothing here keeps the charts.", .rowNotAskable, from: .server) }
            let list = try await charts.titles(of: chart)
            listed.keep(list)
            return list.titles(of: shelf.query.kind)
        }
        let name = logNames[shelf.query] ?? shelf.name
        guard let outcome else {
            rows[shelf.query] = nil
            return
        }
        rows[shelf.query] = outcome
        leaveTopShelf()
        switch outcome {
        case .loaded(let titles):
            let notHere = dim(titles, of: shelf, by: listed.kept)
            log.note("\(Self.name(page)) row \"\(name)\": \(titles.count) titles" + (notHere > 0 ? ", \(notHere) not here yet" : ""))
            if preview == nil, let first = titles.first { preview = Preview(title: first, caption: nil, notHere: isNotHere(first, on: shelf)) }
            keepReady(titles, of: shelf)
        case .failed(let why):
            log.note("\(Self.name(page)) row \"\(name)\" failed: \(exact ?? why)")
        case .idle, .loading:
            break
        }
    }

    /// A chart's row as its list has it: which of the row's titles have
    /// nothing to play yet, for the row to dim and for their pages to
    /// know. It answers how many of the row's are so.
    @discardableResult
    private func dim(_ titles: [Title], of shelf: Shelf, by list: ChartTitles?) -> Int {
        guard let list else { return 0 }
        missing?.note(list)
        let notHere = list.notHere.intersection(titles.map(\.id))
        dimmed[shelf.query] = notHere.isEmpty ? nil : notHere
        return notHere.count
    }

    /// Whether a card of a row is drawn dimmed: its title has nothing
    /// to play yet. Only a chart's row knows; and one the server has
    /// since said came is not dimmed by a list read before that.
    public func isNotHere(_ title: Title, on shelf: Shelf) -> Bool {
        dimmed[shelf.query]?.contains(title.id) == true && missing?.hasCome(title.id) != true
    }

    /// A row came onto the screen: the server is told which trailers
    /// its first posters need, so that the focus finds them there.
    /// Not waited for, and nothing depends on
    /// it: a trailer that was not kept ready is fetched when played.
    private func keepReady(_ titles: [Title], of shelf: Shelf) {
        guard let trailers else { return }
        let first = titles.prefix(Self.rowKeepsReady).filter { $0.trailer != nil }
        guard !first.isEmpty else { return }
        log.note("\(Self.name(page)) row \"\(logNames[shelf.query] ?? shelf.name)\": \(first.count) trailers asked to be kept ready")
        let before = preparing
        preparing = Task {
            await before?.value
            await trailers.prepare(Array(first), soon: false)
        }
    }

    /// The charts' rows that are on the page, asked for again: at every
    /// return to the page.
    /// The source answers at once from what it keeps, and with a list
    /// past its hour it fetches a newer one behind that answer: so a
    /// row is never waited for twice, and what it shows is at most one
    /// return behind the server. A row is changed only where the list
    /// differs, and never under the focus: the row of the card that had
    /// the focus last stays as it is until a return finds the focus
    /// elsewhere. A list that cannot be had, or comes back empty,
    /// changes nothing.
    public func refreshCharts(lastFocusOn card: BrowseCard?) async {
        guard let charts, !refreshesCharts else { return }
        refreshesCharts = true
        defer { refreshesCharts = false }
        for shelf in shelves {
            guard let chart = shelf.query.chart, card?.row != .shelf(shelf.query),
                  case .loaded(let shown)? = rows[shelf.query], !shown.isEmpty,
                  let list = try? await charts.titles(of: chart) else { continue }
            let titles = list.titles(of: shelf.query.kind)
            let notHere = list.notHere.intersection(titles.map(\.id))
            // A title that came, or one found to have nothing, changes
            // its row as a new list does.
            guard !titles.isEmpty, titles != shown || notHere != dimmed[shelf.query] ?? [],
                  case .loaded(shown)? = rows[shelf.query] else { continue }
            rows[shelf.query] = .loaded(titles)
            dim(titles, of: shelf, by: list)
            leaveTopShelf()
            log.note("\(Self.name(page)) row \"\(logNames[shelf.query] ?? shelf.name)\": made anew, \(titles.count) titles"
                + (notHere.isEmpty ? "" : ", \(notHere.count) not here yet"))
            if titles != shown { keepReady(titles, of: shelf) }
        }
    }

    // MARK: the server's own rows

    /// The rows the server brings, asked for at every return to the home
    /// page: something may have come, or a plugin been turned on. The row
    /// that had the focus last is not changed, and an asking that fails
    /// changes nothing.
    public func refreshRows(lastFocusOn card: BrowseCard?) async {
        guard let serversRows, !asksRows else { return }
        asksRows = true
        defer {
            asksRows = false
            if !Task.isCancelled { rowsWereRead = true }
        }
        let answer: ServerRows
        do {
            answer = try await serversRows.rows()
        } catch {
            if !(error is CancellationError) { log.note("home: the server's rows could not be asked for: \((error as? Failure)?.message ?? "something unexpected went wrong")") }
            return
        }
        guard !Task.isCancelled else { return }
        var focus: ShelfQuery?
        if case .shelf(let query)? = card?.row { focus = query }
        let before = fromServer
        fromServer.take(answer, focus: focus)
        guard fromServer != before else { return }
        showRows()
        log.note("home: the server's rows" + (answer.isPartial ? " (not everybody it asked answered)" : "") + ": "
            + (fromServer.rows.isEmpty ? "none" : fromServer.rows.map { "\"\($0.name)\" \($0.titles.count)" }.joined(separator: ", ")))
    }

    private func showRows() {
        func shelf(_ row: ServerRow) -> Shelf {
            Shelf(row.isTheCollection ? phrases.browse.myCollection : row.name, ShelfQuery(serversRow: row.id))
        }
        let kept = Set(fromServer.rows.map { ShelfQuery(serversRow: $0.id) })
        for query in rows.keys where query.isTheServers && !kept.contains(query) {
            rows[query] = nil
            dimmed[query] = nil
            logNames[query] = nil
        }
        for row in fromServer.rows {
            let query = ShelfQuery(serversRow: row.id)
            rows[query] = .loaded(row.titles.map { described[$0.id] ?? $0 })
            dimmed[query] = row.notHere.isEmpty ? nil : row.notHere
            logNames[query] = row.name
        }
        collection = fromServer.collection.map(shelf)
        shelves = fromServer.others.map(shelf) + shelves.filter { !$0.query.isTheServers }
        if preview == nil, let collection, let first = titles(on: collection)?.first {
            preview = Preview(title: first, caption: nil, notHere: isNotHere(first, on: collection))
        }
    }

    /// A card of one of the server's rows came onto the screen: the
    /// catalogue is asked for its picture and its words. A title it does
    /// not know keeps the name the server gave it; one it could not be
    /// asked for is asked for when its card is next there.
    public func describe(_ title: Title, on shelf: Shelf) async {
        guard shelf.query.isTheServers, described[title.id] == nil, !unknown.contains(title.id), describing.insert(title.id).inserted else { return }
        defer { describing.remove(title.id) }
        let found: Title
        do {
            found = try await catalogue.detail(of: title).title
        } catch {
            if (error as? Failure)?.reason == .unknownTitle { unknown.insert(title.id) }
            return
        }
        guard found.id == title.id else { return }
        described[title.id] = found
        for query in rows.keys where query.isTheServers {
            guard case .loaded(var titles)? = rows[query], let place = titles.firstIndex(where: { $0.id == found.id }) else { continue }
            titles[place] = found
            rows[query] = .loaded(titles)
        }
        if let shown = preview, shown.title.id == found.id, shown.trailerTitle != nil {
            preview = Preview(title: found, caption: shown.caption, notHere: shown.notHere)
        }
    }

    // MARK: the streaming services

    /// The home page's tiles, asked for once when the page first shows:
    /// every service's list at once (its source keeps them, and the
    /// service's own page then opens from what was kept). A service
    /// whose list cannot be had, or holds nothing, has no tile.
    public func loadServices() async {
        guard page == .home, !servicesWereAsked, !asksServices else { return }
        asksServices = true
        defer { asksServices = false }
        let tiles = await askServices()
        guard !Task.isCancelled else { return }
        services = tiles
        servicesWereAsked = true
        log.note("home: \(tiles.count) streaming service(s) as tiles, \(tiles.filter { $0.logo != nil }.count) with a logo")
        // A page with nothing to go on with opens on its first tile.
        if preview == nil, let first = tiles.first { preview = Preview(of: first) }
        leaveTopShelf()
    }

    /// The tiles, asked for again at every return to the home page, as
    /// the charts' rows are: a service's logo or its first titles may
    /// have changed, and a service that had no list may have one. Never
    /// while the focus was last on a tile, and a time when no service
    /// can be had changes nothing.
    public func refreshServices(lastFocusOn card: BrowseCard?) async {
        guard page == .home, servicesWereAsked, !asksServices, card?.row != .services else { return }
        asksServices = true
        defer { asksServices = false }
        let tiles = await askServices()
        guard !Task.isCancelled, !tiles.isEmpty, tiles != services else { return }
        services = tiles
        log.note("home: the streaming services made anew, \(tiles.count) as tiles, \(tiles.filter { $0.logo != nil }.count) with a logo")
    }

    private func askServices() async -> [ServiceTile] {
        guard let charts else { return [] }
        let lists = await withTaskGroup(of: (Chart, ChartTitles?).self) { group in
            for chart in Chart.services {
                group.addTask { (chart, try? await charts.titles(of: chart)) }
            }
            var found: [Chart: ChartTitles] = [:]
            for await (chart, list) in group {
                if let list { found[chart] = list }
            }
            return found
        }
        return Chart.services.compactMap { chart in
            guard let list = lists[chart] else { return nil }
            missing?.note(list)
            let leads = list.titles(of: nil).filter { !list.notHere.contains($0.id) }
            guard !leads.isEmpty else { return nil }
            return ServiceTile(chart: chart, name: phrases.browse.service(chart), logo: list.logo,
                               leads: Array(leads.prefix(ServiceTile.named)))
        }
    }

    // MARK: what was finished

    /// The first card of the row of tiles; nil while it has none.
    private var firstTile: BrowseCard? { services.first?.card ?? watched?.card ?? (hasHistoryTile ? Self.historyCard : nil) }

    /// The home page's tile of what was finished, made at every return
    /// to the page: a film may have been played to its credits since.
    /// The tile is the server's answer, and stays as it is where the
    /// server cannot be asked; a server that says none of it has no tile.
    /// Never while the focus was last in the row of tiles: no row is
    /// changed under the focus.
    public func refreshWatched(lastFocusOn card: BrowseCard?) async {
        guard page == .home, card?.row != .services else { return }
        let found: WatchedTitles
        switch await next?.watched() ?? .saysNone {
        case .said(let titles): found = WatchedTitles(said: titles, known: history.entries())
        case .notNow: return
        // A server that says none of it: there is no tile.
        case .saysNone: found = WatchedTitles()
        }
        guard !Task.isCancelled else { return }
        let tile = WatchedTile(of: found)
        guard tile != watched else { return }
        watched = tile
        log.note("home: " + (tile.map { "\($0.films) film(s) and \($0.series) series finished, behind the tile \"Watched\"" }
            ?? "nothing finished, no tile \"Watched\""))
    }

    /// The focus is on the tile of what was finished: the preview is its page's.
    public func focus(_ tile: WatchedTile) {
        previewIsChosen = true
        let next = Preview(of: tile)
        if preview != next { preview = next }
    }

    /// The focus is on the tile of the plays' history: the preview is its
    /// page's, over the picture that was there.
    public func focusHistoryTile() {
        previewIsChosen = true
        let next = Preview(title: preview?.title ?? Title(id: "", kind: .film, name: ""), caption: nil, history: true)
        if preview != next { preview = next }
    }

    // MARK: because you watched

    /// The home page's rows of the titles like what whoever is watching
    /// finished last (`BecauseYouWatched`: up to three, the newest
    /// first), made at every return to the page where what was finished
    /// last has changed, since a play may have ended. Each title is
    /// asked of the server by itself (it keeps a title's rows for a
    /// week and asks nobody for them). The rows are replaced
    /// together, and never while the focus was last in one of them. A
    /// title the server could not be asked about has no row this time,
    /// and the next return asks again.
    public func refreshBecause(lastFocusOn card: BrowseCard?) async {
        guard page == .home, !makesBecause else { return }
        guard let related else {
            becauseWasMade = true
            leaveTopShelf()
            return
        }
        let entries = history.entries()
        let seeds = BecauseYouWatched.seeds(from: entries)
        guard seeds.map(\.id) != becauseFor else { return }
        if case .shelf(let query)? = card?.row, query.isLikeAnother { return }
        makesBecause = true
        defer { makesBecause = false }
        let known = Set(entries.map { $0.title?.id ?? $0.playable.titleID })
        var above = Set<String>()
        var made: [(shelf: Shelf, titles: [Title], logName: String)] = []
        var failed = false
        for var seed in seeds {
            // A play started by a launch argument left only the title's id.
            if seed.name.isEmpty {
                guard let named = try? await catalogue.detail(of: seed).title, !named.name.isEmpty else { continue }
                seed = named
            }
            let found: RelatedTitles?
            do {
                found = try await related.related(to: seed)
            } catch {
                failed = true
                continue
            }
            guard !Task.isCancelled else { return }
            guard let found else { continue }
            missing?.note(found)
            guard let titles = BecauseYouWatched.row(for: seed, of: found, known: known, above: above) else { continue }
            above.formUnion(titles.map(\.id))
            made.append((Shelf(phrases.browse.heading(.becauseYouWatched(seed.name)), ShelfQuery(like: seed)), titles,
                         Phrasebook.english.browse.heading(.becauseYouWatched(seed.name))))
        }
        for shelf in shelves where shelf.query.isLikeAnother {
            rows[shelf.query] = nil
            logNames[shelf.query] = nil
        }
        let rest = shelves.filter { !$0.query.isLikeAnother }
        shelves = rest.filter(\.query.isTheServers) + made.map(\.shelf) + rest.filter { !$0.query.isTheServers }
        for row in made {
            rows[row.shelf.query] = .loaded(row.titles)
            logNames[row.shelf.query] = row.logName
            log.note("home row \"\(row.logName)\": \(row.titles.count) titles")
            keepReady(row.titles, of: row.shelf)
        }
        if made.isEmpty, becauseWasMade == false || becauseFor != nil {
            log.note("home: no \"Because you watched\" row" + (seeds.isEmpty ? ": nothing was finished yet" : " of \(seeds.count) title(s) finished"))
        }
        becauseWasMade = true
        becauseFor = failed ? nil : seeds.map(\.id)
        leaveTopShelf()
    }

    /// Every failed row again, after the page said it had nothing.
    public func retry() async {
        if shelvesFailure != nil || hasNoCatalogue {
            shelvesFailure = nil
            await lookForShelves()
        }
        let failed = shelves.filter { if case .failed? = rows[$0.query] { return true } else { return false } }
        for shelf in failed { rows[shelf.query] = nil }
        await withTaskGroup(of: Void.self) { group in
            for shelf in failed.prefix(3) { group.addTask { await self.load(shelf) } }
        }
    }

    /// What there is to go on with, read again: at every return to the
    /// page, since a play may have moved it. Home only.
    ///
    /// **The row is the server's answer**, asked each time, in its
    /// order: nothing of it is worked out here, and until the answer
    /// comes, or where the server cannot be asked, the row stays as the
    /// server said it last. A server that says none of it has no row.
    public func refreshContinuing() async {
        guard page == .home else { return }
        let items: [ContinueItem]
        asksOfContinuing += 1
        let asked = asksOfContinuing
        switch await next?.continuing() ?? .saysNone {
        case .said(let lines):
            // An answer that another asking has overtaken is not drawn.
            guard !Task.isCancelled, asked == asksOfContinuing else { return }
            items = await ContinueWatching.items(said: lines, known: history.entries(), catalogue: catalogue, in: phrases)
            guard asked == asksOfContinuing else { return }
        case .notNow:
            return
        case .saysNone:
            // A server that says none of it: the row has nothing, and
            // nothing is worked out in its place.
            items = []
        }
        guard !Task.isCancelled else { return }
        // A series whose card says "New episode" says so on its poster.
        let new = Set(items.filter(\.isNew).map(\.title.id))
        if new != newSeries { newSeries = new }
        if items != continuing {
            continuing = items
            log.note("home: \(items.count) to continue watching")
        }
        continuingWasRead = true
        leaveTopShelf()
        // The page opens on what was being watched, also when a row of
        // the catalogue came first.
        if let first = items.first, !previewIsChosen, arrived.isEmpty {
            preview = Preview(title: first.title, caption: first.caption)
        }
    }

    /// What the Apple TV's own home screen shows over the app's icon,
    /// left for it each time this page's part of it was made: what
    /// there is to go on with, a press playing it; with nothing to go
    /// on with, the page's first row of posters (the titles like what
    /// was finished last, or the catalogue's popular series), without
    /// the titles that have nothing to play. Not before the history was
    /// read once, and not while it is still to be found out which row
    /// is the first (the catalogue is still to name its rows too), or
    /// that row is still to come: the home screen is
    /// never given one row to be given another a moment later.
    private func leaveTopShelf() {
        guard page == .home, let topShelf, continuingWasRead else { return }
        var shelf = TopShelf.nothing
        var what = "nothing"
        if !continuing.isEmpty {
            shelf = TopShelf(heading: continueHeading, continuing: continuing)
            what = "\(shelf.cards.count) to continue watching"
        } else if !servicesWereAsked || !becauseWasMade || awaitsShelves {
            return
        } else if let first = visibleShelves.first(where: { !$0.query.isTheServers }) {
            // (Not one of the server's: their titles have a picture only
            // where their cards were on the screen.)
            guard case .loaded(let titles)? = rows[first.query] else { return }
            let notHere = dimmed[first.query] ?? []
            shelf = TopShelf(heading: first.name, titles: titles.filter { !notHere.contains($0.id) })
            what = "\(shelf.cards.count) of \"\(logNames[first.query] ?? first.name)\", with nothing to continue watching"
        }
        if topShelf.leave(shelf) { log.note("top shelf: \(what) left for the Apple TV's home screen") }
    }

    /// Takes a title out of "Continue watching": everything this Apple
    /// TV remembers of it.
    public func forget(_ item: ContinueItem) async {
        var forgot = false
        for entry in history.entries() where (entry.title?.id ?? entry.playable.titleID) == item.title.id {
            history.forget(entry.playable)
            forgot = true
        }
        // A line the server said of a play this device has nothing of:
        // its place is taken out all the same, and the server told so.
        if !forgot { history.forget(item.intent.playable) }
        log.note("home: forgot \(item.title.id)")
        await refreshContinuing()
    }

    // MARK: what was waited for

    /// What came of the titles somebody waits for, found out again and
    /// read again: at every return to the home page, since the server
    /// may have found one since, and a title's page may have been
    /// looked at. Home only.
    public func refreshArrived() async {
        guard page == .home, let waitList else { return }
        show(arrived: waitList.arrived())
        await arrivals?.look()
        guard !Task.isCancelled else { return }
        show(arrived: waitList.arrived())
    }

    private func show(arrived titles: [Title]) {
        guard titles != arrived else { return }
        arrived = titles
        log.note("home: \(titles.count) here now")
        // The page opens on what came, before what was being watched.
        if let first = titles.first, !previewIsChosen { preview = Preview(title: first, caption: nil) }
    }

    // MARK: the list

    /// The list, read again: at every return to the page, since a
    /// title's page may have changed it.
    public func refreshListed() {
        let titles = Self.titles(of: list, on: page)
        guard titles != listed else { return }
        listed = titles
        log.note("\(Self.name(page)): \(titles.count) on My List")
    }

    public func isOnMyList(_ title: Title) -> Bool {
        listed.contains { $0.id == title.id }
    }

    /// Whether the series has a new episode, which its poster says: one
    /// whose card to go on with says so, as the server's row was last
    /// said. A page that has no such row reads what the home page's was.
    public func hasNewEpisode(_ title: Title) -> Bool {
        page == .home ? newSeries.contains(title.id) : next?.newAsLastSaid.contains(title.id) ?? false
    }

    /// Puts a title of this page on the list, or takes it off: what
    /// holding its card offers.
    public func toggleMyList(_ title: Title) {
        if isOnMyList(title) {
            list.remove(title.id)
            log.note("\(Self.name(page)): \(title.id) taken off My List")
        } else {
            list.add(title)
            log.note("\(Self.name(page)): \(title.id) put on My List")
        }
        refreshListed()
    }

    private static func titles(of list: any MyList, on page: BrowsePage) -> [Title] {
        switch page {
        case .home: return list.titles()
        case .series: return list.titles().filter { $0.kind == .series }
        case .films: return list.titles().filter { $0.kind == .film }
        // A kept title does not say where it was made: the anime
        // page has no row of the list. Nor has a service's page.
        case .anime, .service: return []
        }
    }

    /// How many posters a row shows across the screen. A list longer
    /// than that ends in a card that opens the page of the whole list.
    public static let rowFits = 7

    public var listHasMore: Bool { listed.count > Self.rowFits }

    // MARK: the tabs

    /// The row the page begins with; nil while it has none.
    public var topRow: BrowseCard.Row? {
        if !arrived.isEmpty { return .arrived }
        if !continuing.isEmpty { return .continuing }
        if let collection { return .shelf(collection.query) }
        if hasTiles { return .services }
        if !listed.isEmpty { return .list }
        return visibleShelves.first.map { .shelf($0.query) }
    }

    /// Whether the tabs stay over the page. They do while the focus is
    /// in the page's first row, from where up reaches them; further down
    /// they are in the way of the picture and go. `card`: the card that
    /// had the focus last, also while a menu or the tabs have it now;
    /// nil before any card had it.
    public func showsTabs(lastFocusOn card: BrowseCard?) -> Bool {
        // A service's page stands over the tabs, as a title's does.
        if case .service = page { return false }
        guard let card else { return true }
        return card.row == topRow
    }

    /// Where Menu takes the focus from further down the page: the first
    /// card of the first row, from where the tabs are one press up. Nil
    /// in that row already (Menu is the system's there: to the tabs).
    public func top(from card: BrowseCard?) -> BrowseCard? {
        guard let card, let topRow, card.row != topRow else { return nil }
        let first: String?
        switch topRow {
        case .arrived: first = arrived.first?.id
        case .continuing: first = continuing.first?.title.id
        case .services: first = firstTile?.titleID
        case .list: first = listed.first?.id
        case .shelf(let query): first = rows[query]?.value?.first?.id
        case .found: first = nil
        }
        return first.map { BrowseCard(row: topRow, titleID: $0) }
    }

    // MARK: the side bar

    /// Which of the app's sections this page is.
    public var section: AppSection {
        switch page {
        case .home: return .home
        case .series: return .series
        case .films: return .films
        case .anime: return .anime
        // Opened from the home page, and closed back to it.
        case .service: return .home
        }
    }

    /// Whether the side bar stands at the page's left edge: wherever
    /// the tabs do not, so that one of the two is always on the screen.
    /// From the eighth row the tabs are eight presses up; the side bar
    /// is one press to the left of any row's first card.
    public func showsSideBar(lastFocusOn card: BrowseCard?) -> Bool {
        // A service's page is left by Menu, as every page over the tabs.
        if case .service = page { return false }
        return !showsTabs(lastFocusOn: card)
    }

    /// What a press on one of the side bar's entries does: the page's
    /// own goes back to its top, any other opens that section.
    public func sideBar(pressed entry: AppSection) -> SideBarPress {
        if entry == section {
            log.note("\(Self.name(page)): side bar: \(entry.logName), back to the page's top")
            return .backToTheTop
        }
        log.note("\(Self.name(page)): side bar: \(entry.logName) opened")
        return .open(entry)
    }

    // MARK: the focus

    /// The titles of a row whose cards come and go, in its order; nil
    /// for a row of the catalogue, which stays as it came.
    public func titleIDs(in row: BrowseCard.Row) -> [String]? {
        switch row {
        case .arrived: return arrived.map(\.id)
        case .continuing: return continuing.map(\.title.id)
        case .list: return listed.map(\.id)
        case .services, .shelf, .found: return nil
        }
    }

    /// Where the focus belongs once a card has left its row ("Here now",
    /// "Continue watching", "My List"), as the remote took it out or a page did:
    /// the card that took its place, else the row's last one; and when
    /// the row went with its last card, the first card under it.
    /// `before`: the row's titles while the card was there. Nil: the
    /// card is still there, or there is nothing to give the focus to.
    ///
    /// The system gives the focus back to the card a menu or a page was
    /// opened from, and to nothing when that card is gone.
    public func heir(of card: BrowseCard, leaving before: [String]) -> BrowseCard? {
        guard let now = titleIDs(in: card.row), !now.contains(card.titleID),
              let place = before.firstIndex(of: card.titleID) else { return nil }
        if !now.isEmpty { return BrowseCard(row: card.row, titleID: now[min(place, now.count - 1)]) }
        if card.row == .arrived, let first = continuing.first { return BrowseCard(row: .continuing, titleID: first.title.id) }
        if let collection, card.row != .list, let first = titles(on: collection)?.first {
            return BrowseCard(row: .shelf(collection.query), titleID: first.id)
        }
        if card.row != .list, let first = firstTile { return first }
        if card.row != .list, let first = listed.first { return BrowseCard(row: .list, titleID: first.id) }
        for shelf in visibleShelves {
            if let first = titles(on: shelf)?.first { return BrowseCard(row: .shelf(shelf.query), titleID: first.id) }
        }
        return nil
    }

    /// `notHere`: the card is drawn dimmed, and the preview says why.
    public func focus(_ title: Title, notHere: Bool = false) {
        previewIsChosen = true
        let next = Preview(title: title, caption: nil, notHere: notHere)
        if preview != next { preview = next }
    }

    public func focus(_ item: ContinueItem) {
        previewIsChosen = true
        let next = Preview(title: item.title, caption: item.caption)
        if preview != next { preview = next }
    }

    /// The focus is on a service's tile: the preview is the service's.
    public func focus(_ tile: ServiceTile) {
        previewIsChosen = true
        let next = Preview(of: tile)
        if preview != next { preview = next }
    }

    private static func name(_ page: BrowsePage) -> String {
        switch page {
        case .home: return "home"
        case .series: return "series"
        case .films: return "films"
        case .anime: return "anime"
        case .service(let chart): return "\(Phrasebook.english.browse.service(chart))'s page"
        }
    }
}

/// What a closure that runs elsewhere found beside what it returns.
private final class Recorder<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value?

    var kept: Value? { lock.withLock { value } }

    func keep(_ value: Value) {
        lock.withLock { self.value = value }
    }
}
