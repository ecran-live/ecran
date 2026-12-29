import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The home page's row of the streaming services' tiles, a service's
/// own page, and the rows of the titles like what was finished last.
@MainActor
@Suite struct HomeRowsTests {
    private let now = Date(timeIntervalSince1970: 1_797_120_000) // 13 December 2026
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private let endgame = Title(id: "tt4154796", kind: .film, name: "Avengers: Endgame")
    private let jojo = Title(id: "tt2359704", kind: .series, name: "JoJo")
    private let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
    private let wordmark = URL(string: "https://image.tmdb.org/t/p/w500/netflix.png")

    private func model(_ page: BrowsePage = .home, history: MemoryWatchHistory = MemoryWatchHistory(), list: MemoryMyList = MemoryMyList(),
                       catalogue: FakeCatalogue = FakeCatalogue(), charts: FakeCharts? = nil, related: FakeRelated? = nil,
                       missing: MissingTitles? = nil, log: RecordingLog = RecordingLog()) -> BrowseModel {
        // A server says what there is to go on with: here, what the history holds of plays that were left.
        return BrowseModel(page: page, catalogue: catalogue, charts: charts, related: related, history: history, list: list,
                           next: NextTogether(keeping: FakeNext.left(in: history), profile: "ana", log: RecordingLog()), missing: missing, log: log)
    }

    private nonisolated func chart(_ series: Int, _ films: Int, notHere: Set<String> = [], logo: URL? = nil) -> ChartTitles {
        ChartTitles(series: (0..<series).map { Title(id: "tt1\($0)", kind: .series, name: "Series \($0)") },
                    films: (0..<films).map { Title(id: "tt2\($0)", kind: .film, name: "Film \($0)") }, notHere: notHere, logo: logo)
    }

    private func finished(_ title: Title, ago seconds: TimeInterval) -> WatchEntry {
        title.kind == .film
            ? WatchEntry(playable: .film(titleID: title.id), title: title, position: 0, duration: 7200, watched: true,
                         at: now.addingTimeInterval(-seconds))
            : WatchEntry(playable: .episode(seriesID: title.id, season: 1, number: 1), title: title,
                         episode: Episode(seriesID: title.id, season: 1, number: 1), position: 0, duration: 1300, watched: true,
                         at: now.addingTimeInterval(-seconds))
    }

    /// Twelve titles like one, named after it.
    private nonisolated func like(_ seed: String, _ count: Int = 12) -> [Title] {
        (0..<count).map { Title(id: "tt\(seed)\(String(format: "%02d", $0))", kind: .film, name: "Like \(seed) \($0)", trailer: "trailer\(seed)\($0)") }
    }

    // MARK: the tiles

    @Test func everyServiceThatHasAListHasATileInTheRuledOrderWithItsWordmarkAndItsFirstTitles() async {
        let wordmark = wordmark
        let asked = Recorder<Chart>()
        let log = RecordingLog()
        let missing = MissingTitles()
        let home = model(charts: FakeCharts { chart in
            asked.add(chart)
            if chart == .skyShowtime { throw Failure("The server answered HTTP 404.") }
            if chart == .paramountPlus { return ChartTitles(series: [], films: []) }
            return self.chart(3, 3, notHere: ["tt10"], logo: chart == .netflix ? wordmark : nil)
        }, missing: missing, log: log)
        #expect(home.services.isEmpty)
        await home.loadServices()
        #expect(home.services.map(\.chart) == [.netflix, .hboMax, .disneyPlus, .primeVideo, .appleTVPlus])
        #expect(home.services.map(\.name) == ["Netflix", "HBO Max", "Disney+", "Prime Video", "Apple TV+"])
        #expect(home.services[0].logo == wordmark && home.services[1].logo == nil)
        // Its series and its films by turns, without what has nothing to play.
        #expect(home.services[0].leads.map(\.id) == ["tt20", "tt11", "tt21", "tt12"])
        #expect(home.services[0].leadNames == "Film 0 · Series 1 · Film 1 · Series 2")
        #expect(Set(asked.all) == Set(Chart.services) && asked.all.count == 7)
        #expect(log.lines.contains("home: 5 streaming service(s) as tiles, 1 with a logo"))
        // The titles' own pages know what the lists said.
        #expect(missing.contains("tt10"))
        // Asked for once.
        await home.loadServices()
        #expect(asked.all.count == 7)
        // No other page has tiles.
        let series = model(.series, charts: FakeCharts { _ in self.chart(1, 1) })
        await series.loadServices()
        #expect(series.services.isEmpty)
    }

    @Test func theTilesStandUnderContinueWatchingAndOverTheList() async {
        let history = MemoryWatchHistory([WatchEntry(playable: .film(titleID: film.id), title: film, position: 600, duration: 7000, at: now)])
        let home = model(history: history, list: MemoryMyList([friends]), charts: FakeCharts { _ in self.chart(2, 2) })
        await home.loadServices()
        // With nothing read to go on with yet, the tiles are the first row, and the page opens on the first tile.
        #expect(home.topRow == .services)
        #expect(home.preview == BrowseModel.Preview(of: home.services[0]))
        #expect(home.preview?.trailerTitle == nil, "no trailer plays behind a service")
        let tile = home.services[0].card
        #expect(tile == BrowseCard(row: .services, titleID: "netflix"))
        #expect(home.showsTabs(lastFocusOn: tile))
        await home.refreshContinuing()
        #expect(home.topRow == .continuing)
        // What was being watched takes the preview, as ever.
        #expect(home.preview?.title == film && home.preview?.service == nil)
        #expect(!home.showsTabs(lastFocusOn: tile) && home.showsSideBar(lastFocusOn: tile))
        // Menu from the list goes up past the tiles to the first row.
        #expect(home.top(from: BrowseCard(row: .list, titleID: friends.id)) == BrowseCard(row: .continuing, titleID: film.id))
        // The last card of "Continue watching" went: the first tile takes the focus, not the list.
        await home.forget(home.continuing[0])
        #expect(home.heir(of: BrowseCard(row: .continuing, titleID: film.id), leaving: [film.id]) == tile)
        #expect(home.top(from: BrowseCard(row: .list, titleID: friends.id)) == tile)
        // The focus on a tile previews the service.
        home.focus(home.services[2])
        #expect(home.preview?.service?.chart == .disneyPlus)
        home.focus(friends)
        #expect(home.preview?.service == nil)
    }

    @Test func theTilesAreAskedForAgainAtAReturnAndNeverChangedUnderTheFocus() async {
        let lists = Box<ChartTitles?>(chart(2, 2))
        let log = RecordingLog()
        let home = model(charts: FakeCharts { chart in
            guard let list = lists.value else { throw Failure("The server did not answer within 15 s.") }
            return list
        }, log: log)
        // Before they were asked for once there is nothing to ask again.
        await home.refreshServices(lastFocusOn: nil)
        #expect(home.services.isEmpty)
        await home.loadServices()
        let before = home.services
        // The same lists: nothing changes and nothing is said.
        await home.refreshServices(lastFocusOn: nil)
        #expect(home.services == before && !log.lines.contains { $0.contains("made anew") })
        // The server has a wordmark now (a deploy, or a key for TMDB).
        lists.value = chart(2, 2, logo: wordmark)
        await home.refreshServices(lastFocusOn: before[0].card)
        #expect(home.services == before, "not while the focus was last on a tile")
        await home.refreshServices(lastFocusOn: nil)
        #expect(home.services.allSatisfy { $0.logo == wordmark })
        #expect(log.lines.contains("home: the streaming services made anew, 7 as tiles, 7 with a logo"))
        // A server that cannot be asked takes no tile away.
        lists.value = nil
        await home.refreshServices(lastFocusOn: nil)
        #expect(home.services.count == 7)
    }

    // MARK: a service's own page

    @Test func aServicesPageHasItsSeriesAndItsFilmsAndStandsOverTheTabs() async {
        let lists = chart(3, 2, notHere: ["tt21"])
        let log = RecordingLog()
        let page = model(.service(.hboMax), history: MemoryWatchHistory([finished(friends, ago: 60)]), list: MemoryMyList([friends]),
                         charts: FakeCharts { chart in
            #expect(chart == .hboMax)
            return lists
        }, related: FakeRelated { _ in RelatedTitles(similar: self.like("9")) }, log: log)
        #expect(page.shelves.map(\.name) == ["Trending series on HBO Max", "Trending films on HBO Max"])
        #expect(page.shelves.map(\.query) == [ShelfQuery(chart: .hboMax, kind: .series), ShelfQuery(chart: .hboMax, kind: .film)])
        for shelf in page.shelves { await page.load(shelf) }
        #expect(page.titles(on: page.shelves[0]) == lists.series && page.titles(on: page.shelves[1]) == lists.films)
        #expect(page.isNotHere(lists.films[1], on: page.shelves[1]))
        #expect(log.lines.contains("HBO Max's page row \"Trending films on HBO Max\": 2 titles, 1 not here yet"))
        // It has no list, no "Continue watching", no tiles and no rows of its own making.
        await page.refreshContinuing()
        await page.loadServices()
        await page.refreshBecause(lastFocusOn: nil)
        #expect(page.listed.isEmpty && page.continuing.isEmpty && page.services.isEmpty && page.shelves.count == 2)
        // Over the tabs like a title's page: neither the tabs nor the side bar, wherever the focus is.
        let lower = BrowseCard(row: .shelf(page.shelves[1].query), titleID: "tt20")
        for card in [nil, lower] {
            #expect(!page.showsTabs(lastFocusOn: card) && !page.showsSideBar(lastFocusOn: card))
        }
        // Menu from its second row goes to its first card; from the first row it closes the page (the system's).
        #expect(page.top(from: lower) == BrowseCard(row: .shelf(page.shelves[0].query), titleID: "tt10"))
        #expect(page.top(from: BrowseCard(row: .shelf(page.shelves[0].query), titleID: "tt11")) == nil)
        #expect(page.section == .home)
    }

    @Test func aServicesPageWhoseListCannotBeHadSaysWhy() async {
        let page = model(.service(.skyShowtime), charts: FakeCharts())
        for shelf in page.shelves { await page.load(shelf) }
        #expect(page.problem == "The server answered HTTP 404.")
    }

    // MARK: because you watched

    @Test func theTitlesFinishedLastHaveARowEachOfTheTitlesLikeThemNewestFirst() async {
        let history = MemoryWatchHistory([
            finished(friends, ago: 300), finished(endgame, ago: 200), finished(jojo, ago: 100), finished(film, ago: 400),
            // Begun, not finished: no row of it, and it is in no row.
            WatchEntry(playable: .film(titleID: "tt000001"), title: Title(id: "tt000001", kind: .film, name: "Begun"), position: 500,
                       duration: 7000, at: now),
        ])
        let related = FakeRelated { seed in
            switch seed.id {
            // One of them is what was begun, one has nothing to play, one is a title another row above shows.
            case "tt2359704": return RelatedTitles(similar: self.like("1"))
            case "tt4154796":
                return RelatedTitles(similar: [Title(id: "tt000001", kind: .film, name: "Begun"), self.like("1")[0]] + self.like("2"),
                                     notHere: [self.like("2")[3].id])
            default: return RelatedTitles(similar: self.like("3", 5))
            }
        }
        let log = RecordingLog()
        let missing = MissingTitles()
        let source = RecordingTrailers()
        let home = BrowseModel(page: .home, catalogue: FakeCatalogue(), related: related, history: history, list: MemoryMyList(),
                               missing: missing, trailers: source, log: log)
        #expect(home.shelves.isEmpty)
        await home.refreshBecause(lastFocusOn: nil)
        // Three at most, the newest first; the fourth title finished is not asked about.
        #expect(related.asked == [jojo.id, endgame.id, friends.id])
        #expect(home.shelves.map(\.name) == ["Because you watched JoJo", "Because you watched Avengers: Endgame", "Because you watched Friends"])
        let rows = home.shelves.prefix(3).map { home.titles(on: $0)!.map(\.id) }
        #expect(rows[0] == like("1").map(\.id))
        #expect(rows[1] == like("2").map(\.id).filter { $0 != like("2")[3].id })
        #expect(rows[2] == like("3", 5).map(\.id))
        #expect(home.shelves[0].query == ShelfQuery(like: jojo) && home.shelves[0].query.kind == nil)
        #expect(home.visibleShelves.map(\.name) == ["Because you watched JoJo", "Because you watched Avengers: Endgame", "Because you watched Friends"])
        #expect(log.lines.contains("home row \"Because you watched Avengers: Endgame\": 11 titles"))
        // The titles' pages know what has nothing to play, and the rows' first trailers are kept ready.
        #expect(missing.contains(like("2")[3].id))
        await home.preparing?.value
        #expect(source.told.count == 3 && source.told[0].trailers.count == BrowseModel.rowKeepsReady)
    }

    @Test func theRowsAreMadeAnewWhenAnotherTitleWasFinishedAndNeverUnderTheFocus() async {
        let history = MemoryWatchHistory([finished(friends, ago: 300)])
        let related = FakeRelated { seed in RelatedTitles(similar: self.like(seed.id == "tt0108778" ? "1" : "2")) }
        let home = model(history: history, related: related)
        await home.refreshBecause(lastFocusOn: nil)
        #expect(home.shelves.first?.name == "Because you watched Friends")
        // A return with nothing new finished asks nobody.
        await home.refreshBecause(lastFocusOn: nil)
        #expect(related.asked == [friends.id])
        // A film ended. The focus was last in the row of Friends: it stays as it is.
        history.record(finished(endgame, ago: 0))
        let inTheRow = BrowseCard(row: .shelf(home.shelves[0].query), titleID: like("1")[2].id)
        await home.refreshBecause(lastFocusOn: inTheRow)
        #expect(home.shelves.first?.name == "Because you watched Friends" && related.asked == [friends.id])
        // The next return finds the focus elsewhere.
        await home.refreshBecause(lastFocusOn: BrowseCard(row: .services, titleID: "netflix"))
        #expect(home.shelves.prefix(2).map(\.name) == ["Because you watched Avengers: Endgame", "Because you watched Friends"])
        #expect(home.titles(on: home.shelves[1]) == like("1"))
    }

    @Test func aTitleNothingIsKnownOfOrWithTooFewLeftHasNoRowAndAnAskingThatFailedIsMadeAgain() async {
        let history = MemoryWatchHistory([finished(friends, ago: 300), finished(endgame, ago: 200), finished(jojo, ago: 100)])
        let fails = Box(true)
        let related = FakeRelated { seed in
            switch seed.id {
            case "tt2359704": return nil
            case "tt4154796": return RelatedTitles(similar: self.like("2", 3))
            default:
                if fails.value { throw Failure("The server did not answer within 15 s.") }
                return RelatedTitles(similar: self.like("1"))
            }
        }
        let log = RecordingLog()
        let home = model(history: history, related: related, log: log)
        await home.refreshBecause(lastFocusOn: nil)
        #expect(home.shelves.isEmpty)
        #expect(log.lines.contains("home: no \"Because you watched\" row of 3 title(s) finished"))
        // The server answers at the next return: the title it could not be asked about has its row.
        fails.value = false
        await home.refreshBecause(lastFocusOn: nil)
        #expect(home.shelves.first?.name == "Because you watched Friends")
        #expect(home.visibleShelves.map(\.name) == ["Because you watched Friends"])
        // And then nothing is asked again.
        let asked = related.asked.count
        await home.refreshBecause(lastFocusOn: nil)
        #expect(related.asked.count == asked)
    }

    @Test func aTitleFinishedThatIsOnlyAnIDIsNamedByTheCatalogueAndWithNothingFinishedNobodyIsAsked() async {
        // A play started by a launch argument left the title's id alone.
        let unnamed = Title(id: endgame.id, kind: .film, name: "")
        let history = MemoryWatchHistory([finished(unnamed, ago: 100), finished(Title(id: "tt000009", kind: .film, name: ""), ago: 50)])
        let endgame = endgame
        let related = FakeRelated { _ in RelatedTitles(similar: self.like("2")) }
        let home = model(history: history, catalogue: FakeCatalogue(onDetail: { asked in
            // The catalogue does not know the other one.
            guard asked.id == endgame.id else { throw Failure("The server has no such title.") }
            return TitleDetail(title: endgame)
        }), related: related)
        await home.refreshBecause(lastFocusOn: nil)
        #expect(home.shelves.first?.name == "Because you watched Avengers: Endgame")
        #expect(related.asked == [endgame.id])

        let log = RecordingLog()
        let nobody = FakeRelated()
        let fresh = model(related: nobody, log: log)
        await fresh.refreshBecause(lastFocusOn: nil)
        #expect(nobody.asked.isEmpty)
        #expect(log.lines.contains("home: no \"Because you watched\" row: nothing was finished yet"))
        // A page nothing keeps such rows for asks nothing either, and the other pages never do.
        let series = model(.series, history: MemoryWatchHistory([finished(friends, ago: 1)]), related: related)
        await series.refreshBecause(lastFocusOn: nil)
        #expect(series.shelves.allSatisfy { !$0.query.isLikeAnother })
    }
}

/// A value a test changes under a closure.
private final class Box<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Value
    init(_ value: Value) { kept = value }
    var value: Value {
        get { lock.withLock { kept } }
        set { lock.withLock { kept = newValue } }
    }
}
