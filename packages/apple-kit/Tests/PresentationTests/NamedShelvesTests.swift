import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// A page's rows are the catalogue's to name: the page waits for its
/// word and words each row by what the catalogue says it is. The app
/// lists none of its own: where the server has no catalogue, the page
/// says so in one sentence, and asks again when it next shows.
@MainActor
@Suite struct NamedShelvesTests {
    private func named(_ id: String, _ kind: Title.Kind, _ order: ShelfQuery.Order, genre: String? = nil, anime: Bool = false) -> ShelfQuery {
        ShelfQuery(named: id, kind: kind, order: order, genre: genre, anime: anime)
    }

    private func model(_ page: BrowsePage, log: RecordingLog = RecordingLog(), phrases: Phrasebook = .english, charts: FakeCharts? = nil,
                       catalogue: FakeCatalogue) -> BrowseModel {
        return BrowseModel(page: page, catalogue: catalogue, charts: charts, history: MemoryWatchHistory(), list: MemoryMyList(), log: log,
                           phrases: phrases)
    }

    private func titles(_ count: Int) -> [Title] {
        (1...count).map { Title(id: "tt\($0)", kind: .film, name: "Title \($0)") }
    }

    @Test func thePageListsNoneOfTheCataloguesRowsUntilTheCatalogueNamedThem() async {
        let trending = [named("series-trending", .series, .trending), named("movies-trending", .film, .trending)]
        let asked = Counter()
        let found = titles(3)
        let log = RecordingLog()
        let home = model(.home, log: log, catalogue: FakeCatalogue(onShelf: { query in
            #expect(query.named != nil, "a row of the app's own list was asked for")
            return found
        }, onShelves: { page in
            asked.bump()
            #expect(page == .home)
            return trending
        }))
        #expect(home.shelves.isEmpty && home.visibleShelves.isEmpty && home.problem == nil)
        await home.lookForShelves()
        await home.lookForShelves()
        #expect(asked.value == 1)
        #expect(home.shelves.map(\.name) == ["Trending series this week", "Trending films this week"])
        #expect(home.shelves.map(\.query) == trending)
        // They are the page's own rows: shown whether or not the page
        // has tiles or rows of its own making.
        #expect(home.visibleShelves.count == 2)
        for shelf in home.visibleShelves { await home.load(shelf) }
        #expect(home.titles(on: home.shelves[0]) == found && home.preview?.title == found[0])
        #expect(log.lines.contains("home: the catalogue names 2 row(s), 2 with words here"))
        #expect(log.lines.contains("home row \"Trending series this week\": 3 titles"))
    }

    @Test func aRowIsWordedByWhatItSaysItIsOnThePageItIsOn() async {
        let films = [named("a", .film, .popular), named("b", .film, .new(year: 2031)), named("c", .film, .topRated),
                     named("d", .film, .popular, genre: "Sci-Fi"), named("e", .film, .trending), named("f", .series, .popular),
                     named("g", .series, .popular, genre: "Sci-Fi & Fantasy")]
        let page = model(.films, catalogue: FakeCatalogue(onShelves: { _ in films }))
        // The charts' rows lead, as they did; the catalogue's stand under them.
        #expect(page.shelves.count == Chart.services.count && page.shelves.allSatisfy { $0.query.chart != nil })
        await page.lookForShelves()
        #expect(page.shelves.dropFirst(Chart.services.count).map(\.name)
            == ["Popular", "New this year", "Top rated", "Sci-Fi", "Trending films this week", "Popular series", "Sci-Fi & Fantasy series"])

        let anime = [named("a", .series, .popular, anime: true), named("b", .film, .topRated, anime: true),
                     named("c", .series, .popular, genre: "Action & Adventure", anime: true)]
        let inRomanian = model(.anime, phrases: .romanian, catalogue: FakeCatalogue(onShelves: { _ in anime }))
        await inRomanian.lookForShelves()
        #expect(inRomanian.shelves.map(\.name) == ["Seriale anime populare", "Cele mai apreciate filme anime", "Anime de acțiune și aventură"])
    }

    @Test func aRowTheAppHasNoWordsForIsLeftOut() async {
        // Anime that is new or trending, a genre of the best rated, a row of no kind.
        let said = [named("a", .series, .new(year: 2031), anime: true), named("b", .film, .trending, anime: true),
                    named("c", .film, .topRated, genre: "Comedy"), named("d", .film, .popular),
                    ShelfQuery(serversRow: "media/new")]
        let log = RecordingLog()
        let page = model(.anime, log: log, catalogue: FakeCatalogue(onShelves: { _ in said }))
        await page.lookForShelves()
        #expect(page.shelves.map(\.name) == ["Popular films"])
        #expect(log.lines.contains("anime: the catalogue names 5 row(s), 1 with words here"))
        // A catalogue that names nothing at all leaves a page that says so.
        let bare = model(.series, charts: FakeCharts(), catalogue: FakeCatalogue(onShelves: { _ in [] }))
        await bare.lookForShelves()
        for shelf in bare.shelves { await bare.load(shelf) }
        #expect(bare.visibleShelves.isEmpty && bare.problem == "The server answered HTTP 404.")
        let home = model(.home, catalogue: FakeCatalogue(onShelves: { _ in [] }))
        #expect(home.problem == nil)
        await home.lookForShelves()
        #expect(home.problem == "The catalogue has nothing to show.")
    }

    @Test func onAServerWithNoCatalogueThePageSaysSoInOneSentenceAndListsNoRowsOfItsOwn() async {
        let asked = Counter()
        let none = FakeCatalogue(onShelf: { _ in
            Issue.record("a row was asked for that nobody named")
            return []
        }, onShelves: { _ in
            asked.bump()
            throw NoCatalogue()
        })
        for page in [BrowsePage.series, .films, .anime] {
            let log = RecordingLog()
            let bare = model(page, log: log, catalogue: none)
            await bare.lookForShelves()
            for shelf in bare.shelves { await bare.load(shelf) }
            // None of the catalogue's rows, and none of the app's own in their place.
            #expect(bare.shelves.allSatisfy { $0.query.chart != nil }, "\(page)")
            #expect(bare.problemHeadline == "This server has no catalogue yet.")
            #expect(bare.problem == "Its owner adds a key at the server’s page, under “Catalogue”.")
            #expect(bare.notice == nil)
            #expect(log.lines.contains { $0.hasSuffix("the server has no catalogue to name any rows") })
        }
        // A page that has something of its own (a series of the list) says it under that.
        let list = MemoryMyList()
        list.add(Title(id: "tt0046642", kind: .series, name: "Sherlock Holmes"))
        let series = BrowseModel(page: .series, catalogue: none, history: MemoryWatchHistory(), list: list, log: RecordingLog())
        await series.lookForShelves()
        #expect(series.problem == nil)
        #expect(series.notice == "This server has no catalogue yet. Its owner adds a key at the server’s page, under “Catalogue”.")
        // In the app's language.
        let inRomanian = model(.films, phrases: .romanian, catalogue: none)
        await inRomanian.lookForShelves()
        for shelf in inRomanian.shelves { await inRomanian.load(shelf) }
        #expect(inRomanian.problemHeadline == "Serverul acesta nu are încă un catalog.")
        #expect(inRomanian.problem == "Proprietarul lui adaugă o cheie pe pagina serverului, la „Catalogue”.")
        // The home page's rows are the server's own: it says the sentence only where it has nothing at all.
        let home = BrowseModel(page: .home, catalogue: none, history: MemoryWatchHistory(), list: list, log: RecordingLog())
        await home.lookForShelves()
        #expect(home.notice == nil && home.problem == nil)
        let bareHome = model(.home, catalogue: none)
        await bareHome.lookForShelves()
        #expect(bareHome.problemHeadline == "This server has no catalogue yet." && bareHome.problem != nil)
    }

    @Test func aServerThatHasNoCatalogueIsAskedAgainWhenThePageNextShowsAndAtRetry() async {
        let asked = Counter()
        let rows = [named("series-popular", .series, .popular)]
        let page = model(.series, catalogue: FakeCatalogue(onShelves: { _ in
            // Its owner gives it a key after the second asking.
            if asked.bump() <= 2 { throw NoCatalogue() }
            return rows
        }))
        await page.lookForShelves()
        await page.lookForShelves()
        for shelf in page.shelves { await page.load(shelf) }
        #expect(asked.value == 2 && page.problem != nil)
        await page.retry()
        #expect(asked.value == 3 && page.problem == nil && page.notice == nil)
        #expect(page.shelves.last?.name == "Popular" && page.problemHeadline == "The catalogue could not be reached")
        // A service's page has no row of a catalogue's, and asks for none.
        let service = model(.service(.netflix), catalogue: FakeCatalogue(onShelves: { _ in
            Issue.record("a service's page asked the catalogue for its rows")
            return []
        }))
        await service.lookForShelves()
        #expect(service.shelves.count == 2)
    }

    @Test func aCatalogueThatCouldNotBeAskedIsSaidAndAskedAgain() async {
        let asked = Counter()
        let rows = [named("series-popular", .series, .popular)]
        let log = RecordingLog()
        let page = model(.anime, log: log, catalogue: FakeCatalogue(onShelves: { _ in
            if asked.bump() == 1 { throw Failure("Could not reach the server: offline", .unreachable("offline"), from: .server) }
            return rows
        }))
        await page.lookForShelves()
        #expect(page.shelves.isEmpty && page.problem != nil)
        #expect(log.lines.contains("anime: the catalogue could not be asked which rows there are: Could not reach the server: offline"))
        await page.retry()
        #expect(asked.value == 2 && page.problem == nil && page.shelves.map(\.name) == ["Popular series"])
    }
}
