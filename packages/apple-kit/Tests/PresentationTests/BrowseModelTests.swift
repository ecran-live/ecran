import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct BrowseModelTests {
    private let now = Date(timeIntervalSince1970: 1_796_774_400) // 9 December 2026
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", backdrop: URL(string: "https://images.test/b/friends"))
    private let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")

    private func titles(_ count: Int, kind: Title.Kind = .series) -> [Title] {
        (1...count).map { Title(id: "tt\($0)", kind: kind, name: "Title \($0)") }
    }

    private nonisolated static func named(_ id: String, _ kind: Title.Kind, _ order: ShelfQuery.Order, genre: String? = nil,
                                          anime: Bool = false) -> ShelfQuery {
        ShelfQuery(named: id, kind: kind, order: order, genre: genre, anime: anime)
    }

    private let popularSeries = BrowseModelTests.named("series-popular", .series, .popular)
    private let popularFilms = BrowseModelTests.named("movies-popular", .film, .popular)

    /// The rows the tests' catalogue names for a page, as a server's does.
    private nonisolated static func rows(of page: ShelfPage) -> [ShelfQuery] {
        func ranked(_ kind: Title.Kind, _ word: String) -> [ShelfQuery] {
            [named("\(word)-popular", kind, .popular), named("\(word)-new", kind, .new(year: 2026)), named("\(word)-top-rated", kind, .topRated),
             named("\(word)-genre-comedy", kind, .popular, genre: "Comedy"), named("\(word)-genre-drama", kind, .popular, genre: "Drama")]
        }
        switch page {
        case .home: return [named("series-popular", .series, .popular), named("movies-popular", .film, .popular)]
        case .series: return ranked(.series, "series")
        case .films: return ranked(.film, "movies")
        case .anime: return [named("anime-series-popular", .series, .popular, anime: true), named("anime-movies-popular", .film, .popular, anime: true),
                             named("anime-series-genre-action", .series, .popular, genre: "Action", anime: true)]
        }
    }

    /// What a server would say there is to go on with, of what this history holds (`FakeNext.left(in:)`).
    private func said(of history: MemoryWatchHistory) -> NextTogether {
        NextTogether(keeping: FakeNext.left(in: history), profile: "ana", log: RecordingLog())
    }

    /// A page whose catalogue has named its rows, on a server that says what there is to go on with.
    private func model(_ page: BrowsePage = .home, history: MemoryWatchHistory = MemoryWatchHistory(), list: MemoryMyList = MemoryMyList(),
                       log: RecordingLog = RecordingLog(), catalogue: FakeCatalogue, charts: FakeCharts? = nil) async -> BrowseModel {
        var naming = catalogue
        naming.onShelves = { page in Self.rows(of: page) }
        let model = BrowseModel(page: page, catalogue: naming, charts: charts, history: history, list: list, next: said(of: history), log: log)
        await model.lookForShelves()
        return model
    }

    /// The page's row of this query.
    private func shelf(_ query: ShelfQuery, of model: BrowseModel) -> Shelf {
        model.shelves.first { $0.query == query } ?? Shelf("a row the page does not have", query)
    }

    private func episode(_ season: Int, _ number: Int) -> Episode {
        Episode(seriesID: friends.id, season: season, number: number, name: "Episode \(number)")
    }

    // MARK: the rows

    @Test func thePagesOfOneKindHaveTheChartsOverTheCataloguesRowsAndThePageListsNoRowOfItsOwn() async {
        let services = ["Netflix", "HBO Max", "Disney+", "Prime Video", "Apple TV+", "Paramount+", "SkyShowtime"]
        // Before the catalogue named its rows a page lists the charts' alone, and the home page none:
        // it has the services as tiles and makes its own rows.
        let now = BrowseModel(page: .series, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        #expect(now.shelves.map(\.name) == services)
        #expect(BrowseModel(page: .home, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog()).shelves.isEmpty)
        // The catalogue's rows stand under the charts', as the catalogue named them.
        let series = await model(.series, catalogue: FakeCatalogue())
        #expect(series.shelves.prefix(10).map(\.name) == services + ["Popular", "New this year", "Top rated"])
        #expect(series.shelves.allSatisfy { $0.query.kind == .series })
        #expect(series.shelves.prefix(7).map(\.query.chart) == Chart.allCases)
        #expect(series.shelves.contains { $0.query.genre == "Comedy" })
        #expect(await self.model(.films, catalogue: FakeCatalogue()).shelves.allSatisfy { $0.query.kind == .film })
        // The anime page has no chart: nobody keeps one of anime.
        #expect(await self.model(.anime, catalogue: FakeCatalogue()).shelves.allSatisfy { $0.query.chart == nil })
        #expect(await self.model(catalogue: FakeCatalogue()).shelves.map(\.name) == ["Popular series", "Popular films"])
    }

    @Test func aRowIsAskedForOnceAndTheFirstTitleIsPreviewed() async {
        let calls = Counter()
        let found = titles(3)
        let model = await model(.series, catalogue: FakeCatalogue(onShelf: { _ in
            calls.bump()
            return found
        }))
        let shelf = shelf(popularSeries, of: model)
        #expect(model.titles(on: shelf) == nil)
        await model.load(shelf)
        await model.load(shelf)
        #expect(calls.value == 1)
        #expect(model.titles(on: shelf) == found)
        #expect(model.preview?.title == found[0])
    }

    @Test func aRowThatFailsOrIsEmptyIsLeftOut() async {
        let found = titles(2)
        let model = await model(.series, catalogue: FakeCatalogue(onShelf: { query in
            if query.genre == "Comedy" { throw Failure("The server did not answer within 15 s.") }
            return query.order == .topRated ? [] : found
        }))
        for shelf in model.shelves.prefix(11) { await model.load(shelf) }
        let visible = model.visibleShelves.map(\.name)
        #expect(visible.contains("Popular") && visible.contains("New this year"))
        #expect(!visible.contains("Comedy") && !visible.contains("Top rated"))
        // The charts, which nothing here keeps, are left out like any row that fails.
        #expect(!visible.contains("Netflix") && !visible.contains("SkyShowtime"))
        // Rows still to come stay, as empty cards.
        #expect(visible.contains("Drama"))
        #expect(model.problem == nil)
    }

    @Test func whenNothingAtAllCameThePageSaysWhyAndCanAskAgain() async {
        let calls = Counter()
        let found = titles(2)
        let model = await model(.series, catalogue: FakeCatalogue(onShelf: { _ in
            // Each of the catalogue's five rows fails once.
            if calls.bump() <= 5 { throw Failure("Could not reach the server: offline") }
            return found
        }), charts: FakeCharts())
        for shelf in model.shelves { await model.load(shelf) }
        #expect(model.visibleShelves.isEmpty)
        // The catalogue's reason, not that the server has no charts.
        #expect(model.problem == "Could not reach the server: offline")
        await model.retry()
        #expect(model.problem == nil)
        let popular = shelf(popularSeries, of: model)
        await model.load(popular)
        #expect(model.titles(on: popular) == found)
    }

    // MARK: the charts

    private func chart(_ series: Int, _ films: Int) -> ChartTitles {
        ChartTitles(series: (0..<series).map { Title(id: "tt1\($0)", kind: .series, name: "Series \($0)") },
                    films: (0..<films).map { Title(id: "tt2\($0)", kind: .film, name: "Film \($0)") })
    }

    @Test func aChartsRowIsTheServersListOfThePagesKind() async {
        let asked = Recorder<Chart>()
        let lists = chart(3, 2)
        let charts = FakeCharts { chart in
            asked.add(chart)
            return lists
        }
        let log = RecordingLog()
        let series = await model(.series, log: log, catalogue: FakeCatalogue(), charts: charts)
        let netflix = shelf(ShelfQuery(chart: .netflix, kind: .series), of: series)
        await series.load(netflix)
        await series.load(netflix)
        #expect(asked.all == [.netflix])
        #expect(series.titles(on: netflix) == lists.series)
        #expect(series.preview?.title == lists.series[0])
        #expect(log.lines.contains("series row \"Netflix\": 3 titles"))

        let hbo = shelf(ShelfQuery(chart: .hboMax, kind: .series), of: series)
        await series.load(hbo)
        #expect(series.titles(on: hbo) == lists.series)
        let films = await model(.films, catalogue: FakeCatalogue(), charts: charts)
        let disney = shelf(ShelfQuery(chart: .disneyPlus, kind: .film), of: films)
        await films.load(disney)
        #expect(films.titles(on: disney) == lists.films)
        #expect(asked.all == [.netflix, .hboMax, .disneyPlus])
    }

    @Test func aChartsRowHasItsFirstPostersTrailersAskedForAheadLikeAnyRow() async {
        let source = RecordingTrailers()
        let lists = ChartTitles(series: [Title(id: "tt1", kind: .series, name: "One", trailer: "trailer00001")],
                                films: [Title(id: "tt2", kind: .film, name: "Two", trailer: "trailer00002")])
        let model = BrowseModel(page: .films, catalogue: FakeCatalogue(), charts: FakeCharts { _ in lists }, history: MemoryWatchHistory(),
                                list: MemoryMyList(), trailers: source, log: RecordingLog())
        await model.load(model.shelves[0])
        await model.preparing?.value
        #expect(source.told == [RecordingTrailers.Told(["trailer00002"], soon: false)])
    }

    /// The server's lists, which a test makes anew.
    private final class Lists: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: ChartTitles
        private var fails = false
        init(_ lists: ChartTitles) { kept = lists }
        func become(_ lists: ChartTitles) { lock.withLock { kept = lists } }
        func fail() { lock.withLock { fails = true } }
        func now() throws -> ChartTitles {
            try lock.withLock {
                if fails { throw Failure("The server did not answer within 15 s.") }
                return kept
            }
        }
    }

    @Test func aChartsRowOnThePageIsAskedForAgainAtAReturnAndChangedWhereItsListWasMadeAnew() async {
        let lists = Lists(chart(3, 2))
        let asked = Recorder<Chart>()
        let source = RecordingTrailers()
        let log = RecordingLog()
        let home = BrowseModel(page: .series, catalogue: FakeCatalogue(), charts: FakeCharts { chart in
            asked.add(chart)
            return try lists.now()
        }, history: MemoryWatchHistory(), list: MemoryMyList(), trailers: source, log: log)
        let netflix = shelf(ShelfQuery(chart: .netflix, kind: .series), of: home)
        let hbo = shelf(ShelfQuery(chart: .hboMax, kind: .series), of: home)
        // Before a row came there is nothing to ask again.
        await home.refreshCharts(lastFocusOn: nil)
        #expect(asked.all.isEmpty)
        await home.load(netflix)
        await home.load(hbo)

        // The same list again: the rows that are there are asked for, the others are not, and nothing changes.
        await home.refreshCharts(lastFocusOn: nil)
        #expect(asked.all == [.netflix, .hboMax, .netflix, .hboMax])
        #expect(!log.lines.contains { $0.contains("made anew") })

        // The server made its lists anew.
        let newer = ChartTitles(series: [Title(id: "tt90", kind: .series, name: "New", trailer: "trailer00090")], films: chart(0, 2).films)
        lists.become(newer)
        await home.refreshCharts(lastFocusOn: nil)
        #expect(home.titles(on: netflix)?.map(\.id) == ["tt90"])
        #expect(home.titles(on: hbo)?.map(\.id) == ["tt90"])
        #expect(log.lines.contains("series row \"Netflix\": made anew, 1 titles"))
        // The new first posters' trailers are asked for ahead, like a row's that came.
        await home.preparing?.value
        #expect(source.told.last == RecordingTrailers.Told(["trailer00090"], soon: false))
    }

    @Test func theRowUnderTheFocusStaysAsItIsUntilAReturnFindsTheFocusElsewhere() async {
        let lists = Lists(chart(3, 2))
        let home = await model(.series, catalogue: FakeCatalogue(), charts: FakeCharts { _ in try lists.now() })
        let netflix = shelf(ShelfQuery(chart: .netflix, kind: .series), of: home)
        let hbo = shelf(ShelfQuery(chart: .hboMax, kind: .series), of: home)
        await home.load(netflix)
        await home.load(hbo)
        let before = home.titles(on: netflix)
        lists.become(chart(1, 1))
        // A title's page was opened from a Netflix card and closed again: that row does not move under it.
        await home.refreshCharts(lastFocusOn: BrowseCard(row: .shelf(netflix.query), titleID: "tt11"))
        #expect(home.titles(on: netflix) == before)
        #expect(home.titles(on: hbo)?.map(\.id) == ["tt10"])
        // The focus is in another row at the next return.
        await home.refreshCharts(lastFocusOn: BrowseCard(row: .shelf(hbo.query), titleID: "tt10"))
        #expect(home.titles(on: netflix)?.map(\.id) == ["tt10"])
    }

    @Test func aListThatCannotBeHadOrComesBackEmptyChangesNothing() async {
        let lists = Lists(chart(3, 2))
        let log = RecordingLog()
        let home = await model(.series, log: log, catalogue: FakeCatalogue(), charts: FakeCharts { _ in try lists.now() })
        let netflix = shelf(ShelfQuery(chart: .netflix, kind: .series), of: home)
        await home.load(netflix)
        let before = home.titles(on: netflix)
        lists.become(ChartTitles(series: [], films: []))
        await home.refreshCharts(lastFocusOn: nil)
        #expect(home.titles(on: netflix) == before)
        lists.fail()
        await home.refreshCharts(lastFocusOn: nil)
        #expect(home.titles(on: netflix) == before && home.visibleShelves.contains(netflix))
        #expect(!log.lines.contains { $0.contains("failed") || $0.contains("made anew") })
        // A page that nothing keeps charts for asks nothing.
        await model(catalogue: FakeCatalogue()).refreshCharts(lastFocusOn: nil)
    }

    // MARK: what has nothing to play yet, and what came

    @Test func aChartsRowDimsTheTitlesItsListSaysHaveNothingToPlayAndTheirPagesKnow() async {
        let lists = ChartTitles(series: chart(3, 0).series, films: chart(0, 2).films, notHere: ["tt11", "tt21"])
        let log = RecordingLog()
        let missing = MissingTitles()
        let series = BrowseModel(page: .series, catalogue: FakeCatalogue(), charts: FakeCharts { _ in lists },
                                 history: MemoryWatchHistory(), list: MemoryMyList(), missing: missing, log: log)
        let netflix = shelf(ShelfQuery(chart: .netflix, kind: .series), of: series)
        await series.load(netflix)
        let row = series.titles(on: netflix)!
        #expect(row.filter { series.isNotHere($0, on: netflix) }.map(\.id) == ["tt11"])
        #expect(log.lines.contains("series row \"Netflix\": 3 titles, 1 not here yet"))
        // The whole list is noted, the other kind's titles too: their pages know.
        #expect(missing.contains("tt11") && missing.contains("tt21") && !missing.contains("tt10"))
        // A row that was not asked for dims nothing, and a page of one kind dims its own only.
        #expect(!series.isNotHere(row[1], on: shelf(ShelfQuery(chart: .hboMax, kind: .series), of: series)))
        let films = BrowseModel(page: .films, catalogue: FakeCatalogue(), charts: FakeCharts { _ in lists },
                                history: MemoryWatchHistory(), list: MemoryMyList(), missing: missing, log: log)
        let disney = shelf(ShelfQuery(chart: .disneyPlus, kind: .film), of: films)
        await films.load(disney)
        #expect(films.dimmed[disney.query] == ["tt21"])
        #expect(log.lines.contains("films row \"Disney+\": 2 titles, 1 not here yet"))
        // One the server has since said came is not dimmed by the list read before.
        missing.came(["tt21"])
        #expect(films.titles(on: disney)!.filter { films.isNotHere($0, on: disney) }.isEmpty)
        #expect(row.filter { series.isNotHere($0, on: netflix) }.map(\.id) == ["tt11"])
        // The preview says it of the card under the focus.
        series.focus(row[1], notHere: series.isNotHere(row[1], on: netflix))
        #expect(series.preview == BrowseModel.Preview(title: row[1], caption: nil, notHere: true))
        series.focus(row[0])
        #expect(series.preview?.notHere == false)
    }

    @Test func aTitleThatCameIsNoLongerDimmedAtAReturnButNeverUnderTheFocus() async {
        let lists = Lists(ChartTitles(series: chart(2, 0).series, films: [], notHere: ["tt11"]))
        let log = RecordingLog()
        let home = await model(.series, log: log, catalogue: FakeCatalogue(), charts: FakeCharts { _ in try lists.now() })
        let netflix = shelf(ShelfQuery(chart: .netflix, kind: .series), of: home)
        await home.load(netflix)
        #expect(home.dimmed[netflix.query] == ["tt11"])
        // The same titles, and the server has found a release of the second.
        lists.become(chart(2, 0))
        await home.refreshCharts(lastFocusOn: BrowseCard(row: .shelf(netflix.query), titleID: "tt11"))
        #expect(home.dimmed[netflix.query] == ["tt11"])
        await home.refreshCharts(lastFocusOn: nil)
        #expect(home.dimmed[netflix.query] == nil)
        #expect(log.lines.last == "series row \"Netflix\": made anew, 2 titles")
        // And one found to have nothing is dimmed at the next return.
        lists.become(ChartTitles(series: chart(2, 0).series, films: [], notHere: ["tt10"]))
        await home.refreshCharts(lastFocusOn: nil)
        #expect(home.dimmed[netflix.query] == ["tt10"])
        #expect(log.lines.last == "series row \"Netflix\": made anew, 2 titles, 1 not here yet")
    }

    @Test func whatCameLeadsTheHomePageUntilItsPageWasOpened() async {
        let waited = Title(id: "tt0204714", kind: .film, name: "Ultraman")
        let list = MemoryWaitList(waiting: [waited])
        let releases = FakeReleases { _ in ["tt0204714": true] }
        let log = RecordingLog()
        let now = now
        let history = MemoryWatchHistory([WatchEntry(playable: .film(titleID: film.id), title: film, position: 1200, duration: 7200, at: now)])
        let home = BrowseModel(page: .home, catalogue: FakeCatalogue(), history: history, list: MemoryMyList([friends]),
                               waitList: list, arrivals: Arrivals(waitList: list, releases: releases, log: log), next: said(of: history), log: log)
        await home.refreshContinuing()
        #expect(home.arrived.isEmpty && home.topRow == .continuing)
        #expect(home.arrivedHeading == "Here now")
        await home.refreshArrived()
        #expect(home.arrived == [waited] && home.topRow == .arrived)
        #expect(log.lines.suffix(2) == ["waiting: here now: tt0204714 (0 still waited for)", "home: 1 here now"])
        // The page opens on it, and Menu from further down goes to it.
        #expect(home.preview?.title == waited)
        #expect(home.top(from: BrowseCard(row: .list, titleID: friends.id)) == BrowseCard(row: .arrived, titleID: waited.id))
        #expect(home.showsTabs(lastFocusOn: BrowseCard(row: .arrived, titleID: waited.id)))
        #expect(!home.showsTabs(lastFocusOn: BrowseCard(row: .continuing, titleID: film.id)))
        // Its page was opened: at the return it has left the row, and the focus goes to the row under it.
        list.seen(waited.id)
        await home.refreshArrived()
        #expect(home.arrived.isEmpty && home.topRow == .continuing)
        #expect(home.heir(of: BrowseCard(row: .arrived, titleID: waited.id), leaving: [waited.id]) == BrowseCard(row: .continuing, titleID: film.id))
        // The other pages have no such row, and with more than one profile it says whose.
        let series = BrowseModel(page: .series, catalogue: FakeCatalogue(), history: history, list: MemoryMyList(),
                                 waitList: MemoryWaitList(arrived: [waited]), log: log, viewer: "Ana")
        await series.refreshArrived()
        #expect(series.arrived.isEmpty && series.arrivedHeading == "Here now for Ana")
    }

    @Test func whatCameAtAnEarlierLaunchIsThereBeforeAnybodyIsAsked() {
        let waited = Title(id: "tt0204714", kind: .film, name: "Ultraman")
        let home = BrowseModel(page: .home, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(),
                               waitList: MemoryWaitList(arrived: [waited]), log: RecordingLog())
        #expect(home.arrived == [waited] && home.topRow == .arrived && home.problem == nil)
    }

    // MARK: the focus

    @Test func thePreviewFollowsTheFocus() async {
        let found = titles(3)
        let model = await model(.series, catalogue: FakeCatalogue(onShelf: { _ in found }))
        await model.load(shelf(popularSeries, of: model))
        model.focus(found[2])
        #expect(model.preview == BrowseModel.Preview(title: found[2], caption: nil))
    }

    // MARK: continue watching

    @Test func anUnfinishedPlayIsResumedAndSaysWhatIsLeft() async {
        let history = MemoryWatchHistory([
            WatchEntry(playable: episode(10, 1).playable, title: friends, episode: episode(10, 1), position: 180, duration: 1320, at: now),
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 1200, duration: 7200, at: now.addingTimeInterval(-60)),
        ])
        let model = await model(history: history, catalogue: FakeCatalogue())
        await model.refreshContinuing()
        #expect(model.continuing.map(\.caption) == ["S10 · E1 · 19 min left", "1 h 40 min left"])
        #expect(model.continuing[0].intent == PlayIntent(title: friends, episode: episode(10, 1)))
        #expect(abs(model.continuing[0].fraction - 180.0 / 1320) < 0.001)
        // The page opens on what was being watched.
        #expect(model.preview == BrowseModel.Preview(title: friends, caption: "S10 · E1 · 19 min left"))
    }

    @Test func thePageOpensOnWhatWasBeingWatchedAlsoWhenARowCameFirstUntilSomebodyMovesTheFocus() async {
        let history = MemoryWatchHistory([
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 1200, duration: 7200, at: now),
        ])
        let found = titles(3)
        let model = await model(history: history, catalogue: FakeCatalogue(onShelf: { _ in found }))
        await model.load(shelf(popularSeries, of: model))
        #expect(model.preview?.title == found[0])
        await model.refreshContinuing()
        #expect(model.preview == BrowseModel.Preview(title: film, caption: "1 h 40 min left"))
        // A focus is a choice: coming back to the page does not take it away.
        model.focus(found[1])
        await model.refreshContinuing()
        #expect(model.preview == BrowseModel.Preview(title: found[1], caption: nil))
    }

    @Test func aTitleCanBeTakenOffTheRow() async {
        let history = MemoryWatchHistory([
            WatchEntry(playable: episode(10, 1).playable, title: friends, episode: episode(10, 1), position: 180, duration: 1320, at: now),
            WatchEntry(playable: episode(9, 24).playable, title: friends, episode: episode(9, 24), position: 0, duration: 1320, watched: true,
                       at: now.addingTimeInterval(-86_400)),
        ])
        let model = await model(history: history, catalogue: FakeCatalogue())
        await model.refreshContinuing()
        await model.forget(model.continuing[0])
        #expect(model.continuing.isEmpty)
        #expect(history.entries().isEmpty)
    }

    @Test func theRowSaysWhoseItIsWhereThereIsMoreThanOneProfile() async {
        #expect(await model(catalogue: FakeCatalogue()).continueHeading == "Continue watching")
        let anas = BrowseModel(page: .home, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog(),
                               viewer: "Ana")
        #expect(anas.continueHeading == "Continue watching for Ana")
    }

    @Test func onlyTheHomePageContinues() async {
        let history = MemoryWatchHistory([
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 1200, duration: 7200, at: now),
        ])
        let model = await model(.films, history: history, catalogue: FakeCatalogue())
        await model.refreshContinuing()
        #expect(model.continuing.isEmpty)
    }

    // MARK: the list

    @Test func theListIsThereAtOnceTheOneAddedLastFirst() async {
        let list = MemoryMyList([film, friends])
        let model = await model(list: list, catalogue: FakeCatalogue())
        #expect(model.listHeading == "My List")
        #expect(model.listed == [film, friends])
        #expect(model.isOnMyList(friends) && !model.isOnMyList(Title(id: "tt1", kind: .film, name: "Another")))
    }

    @Test func theSeriesAndTheFilmsPagesListTheirOwnKind() async {
        let list = MemoryMyList([film, friends])
        #expect(await model(.series, list: list, catalogue: FakeCatalogue()).listed == [friends])
        #expect(await model(.films, list: list, catalogue: FakeCatalogue()).listed == [film])
    }

    @Test func holdingAPosterPutsItOnTheListOrTakesItOff() async {
        let list = MemoryMyList()
        let log = RecordingLog()
        let model = await model(list: list, log: log, catalogue: FakeCatalogue())
        model.toggleMyList(friends)
        model.toggleMyList(film)
        #expect(model.listed == [film, friends])
        #expect(list.titles() == [film, friends])
        model.toggleMyList(friends)
        #expect(model.listed == [film])
        #expect(!list.contains(friends.id))
        #expect(log.lines.filter { $0.contains("My List") } == ["home: tt0108778 put on My List", "home: 1 on My List", "home: tt0083658 put on My List",
                                                                "home: 2 on My List", "home: tt0108778 taken off My List", "home: 1 on My List"])
    }

    @Test func aReturnToThePageReadsTheListAgain() async {
        let list = MemoryMyList()
        let model = await model(list: list, catalogue: FakeCatalogue())
        #expect(model.listed.isEmpty)
        // Put on it from the title's own page.
        list.add(friends)
        model.refreshListed()
        #expect(model.listed == [friends])
    }

    @Test func aPageWithOnlyItsListStillHasSomethingToShow() async {
        let model = await model(list: MemoryMyList([friends]), catalogue: FakeCatalogue(onShelf: { _ in throw Failure("The server did not answer within 15 s.") }))
        for shelf in model.shelves { await model.load(shelf) }
        #expect(model.visibleShelves.isEmpty)
        #expect(model.problem == nil)
        model.toggleMyList(friends)
        #expect(model.problem == "The server did not answer within 15 s.")
    }

    @Test func theListSaysWhoseItIsWhereThereIsMoreThanOneProfile() {
        let anas = BrowseModel(page: .home, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog(),
                               viewer: "Ana")
        #expect(anas.listHeading == "Ana’s List")
    }

    // MARK: where the focus goes when a card leaves its row

    @Test func theCardThatTakesThePlaceOfOneTakenOffTheListGetsTheFocus() async {
        let three = titles(3)
        let list = MemoryMyList(three)
        let model = await model(list: list, catalogue: FakeCatalogue())
        let before = three.map(\.id)
        // Still there: the system gives the focus back by itself.
        #expect(model.heir(of: BrowseCard(row: .list, titleID: "tt2"), leaving: before) == nil)
        model.toggleMyList(three[1])
        #expect(model.heir(of: BrowseCard(row: .list, titleID: "tt2"), leaving: before) == BrowseCard(row: .list, titleID: "tt3"))
        // The last of the row: the one that is last now.
        model.toggleMyList(three[2])
        #expect(model.heir(of: BrowseCard(row: .list, titleID: "tt3"), leaving: ["tt1", "tt3"]) == BrowseCard(row: .list, titleID: "tt1"))
        // A card of the catalogue never leaves, and a card that was never in the row has no heir.
        let shelf = BrowseCard.Row.shelf(model.shelves[0].query)
        #expect(model.heir(of: BrowseCard(row: shelf, titleID: "tt2"), leaving: before) == nil)
        #expect(model.heir(of: BrowseCard(row: .list, titleID: "tt9"), leaving: before) == nil)
    }

    @Test func whenTheListGoesWithItsLastCardTheFirstPosterUnderItGetsTheFocus() async {
        let found = titles(3, kind: .film)
        let list = MemoryMyList([friends])
        let model = await model(list: list, catalogue: FakeCatalogue(onShelf: { query in query.kind == .film ? found : [] }))
        // Taken off on the title's own page, while the home page was underneath.
        list.remove(friends.id)
        model.refreshListed()
        let card = BrowseCard(row: .list, titleID: friends.id)
        // No row of the catalogue has come yet: nothing to give it to.
        #expect(model.heir(of: card, leaving: [friends.id]) == nil)
        await model.loadServices()
        for shelf in model.shelves { await model.load(shelf) }
        // No service is kept here, and "Popular series" came back empty and is left out: the films' row is the first.
        #expect(model.heir(of: card, leaving: [friends.id]) == BrowseCard(row: .shelf(popularFilms), titleID: "tt1"))
    }

    @Test func aCardTakenOutOfContinueWatchingHandsTheFocusOn() async {
        let history = MemoryWatchHistory([
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 1200, duration: 7200, at: now),
            WatchEntry(playable: episode(10, 1).playable, title: friends, episode: episode(10, 1), position: 300, duration: 1320,
                       at: now.addingTimeInterval(-60)),
        ])
        let model = await model(history: history, list: MemoryMyList([friends]), catalogue: FakeCatalogue())
        await model.refreshContinuing()
        #expect(model.titleIDs(in: .continuing) == [film.id, friends.id])
        let before = [film.id, friends.id]
        await model.forget(model.continuing[0])
        #expect(model.heir(of: BrowseCard(row: .continuing, titleID: film.id), leaving: before) == BrowseCard(row: .continuing, titleID: friends.id))
        // The row's last card: the list is the row under it.
        await model.forget(model.continuing[0])
        #expect(model.continuing.isEmpty)
        #expect(model.heir(of: BrowseCard(row: .continuing, titleID: friends.id), leaving: [friends.id]) == BrowseCard(row: .list, titleID: friends.id))
    }

    // MARK: the tabs, and the page of the whole list

    @Test func theTabsStayWhileTheFocusIsInTheFirstRowAndGoFurtherDown() async {
        let found = titles(3)
        let list = MemoryMyList([film])
        let model = await model(list: list, catalogue: FakeCatalogue(onShelf: { _ in found }))
        await model.loadServices()
        for shelf in model.shelves { await model.load(shelf) }
        let listed = BrowseCard(row: .list, titleID: film.id)
        let lower = BrowseCard(row: .shelf(popularSeries), titleID: found[1].id)
        #expect(model.topRow == .list)
        // Before any card had the focus, and in the first row.
        #expect(model.showsTabs(lastFocusOn: nil))
        #expect(model.showsTabs(lastFocusOn: listed))
        #expect(!model.showsTabs(lastFocusOn: lower))
        // Menu from further down goes to the first card of the first
        // row; in that row it is the system's.
        #expect(model.top(from: lower) == listed)
        #expect(model.top(from: listed) == nil)
        #expect(model.top(from: nil) == nil)
        // The first row went: the one under it is the first now.
        list.remove(film.id)
        model.refreshListed()
        #expect(model.topRow == .shelf(popularSeries))
        #expect(model.showsTabs(lastFocusOn: lower))
    }

    // MARK: the rows' trailers, kept ready

    @Test func aRowThatCameOntoTheScreenHasItsFirstPostersTrailersAskedForAhead() async {
        let found = (1...9).map { Title(id: "tt\($0)", kind: .series, name: "Title \($0)", trailer: $0 == 2 ? nil : "trailer0000\($0)") }
        let source = RecordingTrailers()
        let log = RecordingLog()
        let model = BrowseModel(page: .series, catalogue: FakeCatalogue(onShelf: { _ in found }).naming(Self.rows(of: .series)),
                                history: MemoryWatchHistory(), list: MemoryMyList(), trailers: source, log: log)
        await model.lookForShelves()
        let popular = shelf(popularSeries, of: model)
        await model.load(popular)
        await model.preparing?.value
        // The first six posters' trailers, less the one that names none; nobody is looking at any of them yet.
        #expect(source.told == [RecordingTrailers.Told(["trailer00001", "trailer00003", "trailer00004", "trailer00005", "trailer00006"], soon: false)])
        #expect(log.lines.contains("series row \"Popular\": 5 trailers asked to be kept ready"))
        // Asked for once, like the row itself; the next row is another ask.
        await model.load(popular)
        await model.load(model.shelves[9])
        await model.preparing?.value
        #expect(source.told.count == 2)
        // A page without a source of trailers asks nothing; nor does a row with none to name.
        let bare = titles(3)
        let none = await self.model(catalogue: FakeCatalogue(onShelf: { _ in bare }))
        await none.load(shelf(popularSeries, of: none))
        #expect(none.preparing == nil)
    }

    // MARK: the side bar

    @Test func theSideBarStandsWhereverTheTabsDoNot() async {
        let found = titles(3)
        let model = await model(list: MemoryMyList([film]), catalogue: FakeCatalogue(onShelf: { _ in found }))
        await model.load(model.shelves[0])
        let first = BrowseCard(row: .list, titleID: film.id)
        let lower = BrowseCard(row: .shelf(model.shelves[0].query), titleID: found[0].id)
        // One of the two is on the screen, never both and never neither.
        for card in [nil, first, lower] {
            #expect(model.showsSideBar(lastFocusOn: card) != model.showsTabs(lastFocusOn: card))
        }
        #expect(!model.showsSideBar(lastFocusOn: nil))
        #expect(!model.showsSideBar(lastFocusOn: first))
        #expect(model.showsSideBar(lastFocusOn: lower))
    }

    @Test func theSideBarListsTheSectionsInTheTabsOrder() {
        #expect(AppSection.allCases.map { $0.name(in: Phrasebook.english.sections) } == ["Search", "Home", "Series", "Films", "Anime", "Settings", "Profiles"])
    }

    // MARK: anime

    @Test func theAnimePageHasRowsOfSeriesAndOfFilmsAndNothingButAnime() async {
        let model = await model(.anime, list: MemoryMyList([friends, film]), catalogue: FakeCatalogue())
        #expect(model.section == .anime)
        #expect(model.shelves.prefix(2).map(\.name) == ["Popular anime series", "Popular anime films"])
        #expect(model.shelves.contains { $0.name == "Action anime" && $0.query.genre == "Action" })
        let allAnime = model.shelves.allSatisfy { $0.query.anime }
        #expect(allAnime)
        let queries = Set(model.shelves.map { $0.query })
        #expect(queries.count == model.shelves.count, "no row twice")
        // A kept title does not say where it was made: no row of the list there.
        #expect(model.listed.isEmpty)
        // The other pages ask for no anime row.
        let home = await self.model(.home, catalogue: FakeCatalogue())
        let noneAnime = home.shelves.allSatisfy { !$0.query.anime }
        #expect(noneAnime)
        // Its own entry in the side bar goes back to its top.
        #expect(model.sideBar(pressed: .anime) == .backToTheTop)
        #expect(home.sideBar(pressed: .anime) == .open(.anime))
    }

    @Test func aPressInTheSideBarGoesBackToThePagesTopOrOpensAnotherSection() async {
        let log = RecordingLog()
        let home = await model(log: log, catalogue: FakeCatalogue())
        #expect(home.section == .home)
        #expect(home.sideBar(pressed: .home) == .backToTheTop)
        #expect(home.sideBar(pressed: .series) == .open(.series))
        #expect(home.sideBar(pressed: .profiles) == .open(.profiles))
        #expect(log.lines.suffix(3) == ["home: side bar: Home, back to the page's top",
                                        "home: side bar: Series opened",
                                        "home: side bar: Profiles opened"])
        // Each browse page knows which entry is its own.
        let films = await model(.films, catalogue: FakeCatalogue())
        #expect(films.section == .films)
        #expect(films.sideBar(pressed: .films) == .backToTheTop)
        #expect(films.sideBar(pressed: .home) == .open(.home))
        #expect(await model(.series, catalogue: FakeCatalogue()).sideBar(pressed: .series) == .backToTheTop)
    }

    @Test func continueWatchingIsTheFirstRowWhereThereIsOne() async {
        let history = MemoryWatchHistory()
        history.record(WatchEntry(playable: .film(titleID: film.id), title: film, position: 600, duration: 7000, at: now))
        let model = await model(history: history, list: MemoryMyList([friends]), catalogue: FakeCatalogue())
        await model.refreshContinuing()
        #expect(model.topRow == .continuing)
        #expect(model.top(from: BrowseCard(row: .list, titleID: friends.id)) == BrowseCard(row: .continuing, titleID: film.id))
    }

    @Test func aListLongerThanTheScreenIsWideOffersThePageOfAllOfIt() async {
        let fits = await model(list: MemoryMyList(titles(BrowseModel.rowFits)), catalogue: FakeCatalogue())
        #expect(!fits.listHasMore)
        let more = await model(list: MemoryMyList(titles(BrowseModel.rowFits + 1)), catalogue: FakeCatalogue())
        #expect(more.listHasMore)
        // On a page of one kind the row counts that kind only.
        let mixed = MemoryMyList(titles(5) + titles(5, kind: .film).map { Title(id: "f" + $0.id, kind: .film, name: $0.name) })
        #expect(await model(list: mixed, catalogue: FakeCatalogue()).listHasMore)
        let ofSeries = await model(.series, list: mixed, catalogue: FakeCatalogue())
        #expect(!ofSeries.listHasMore)
    }
}
