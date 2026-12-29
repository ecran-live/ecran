import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The rows a server brings to the home page: where they stand, when they
/// change, and what the catalogue is asked for them.
@MainActor
@Suite struct ServerRowsTests {
    private let now = Date(timeIntervalSince1970: 1_797_120_000)
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private let night = Title(id: "tt0063350", kind: .film, name: "Night of the Living Dead", year: "1968")

    private nonisolated func bare(_ row: Int, _ count: Int) -> [Title] {
        (0..<count).map { Title(id: "tt\(1_000_000 + row * 1000 + $0)", kind: .film, name: "Film \($0)") }
    }
    private nonisolated func collection(_ titles: [Title]) -> ServerRow {
        ServerRow(id: "collection/new", name: "The server's words", titles: titles, isTheCollection: true)
    }
    private nonisolated func plugins(_ name: String, _ titles: [Title], notHere: Set<String> = []) -> ServerRow {
        ServerRow(id: "media/\(name)", name: name, titles: titles, notHere: notHere)
    }

    private func home(_ rows: FakeRows?, page: BrowsePage = .home, catalogue: FakeCatalogue = FakeCatalogue(), related: FakeRelated? = nil,
                      history: MemoryWatchHistory = MemoryWatchHistory(), list: MemoryMyList = MemoryMyList(), topShelf: (any TopShelfStore)? = nil,
                      phrases: Phrasebook = .english, log: RecordingLog = RecordingLog()) -> BrowseModel {
        return BrowseModel(page: page, catalogue: catalogue, related: related, serversRows: rows, history: history, list: list,
                           next: NextTogether(keeping: FakeNext.left(in: history), profile: "ana", log: RecordingLog()), topShelf: topShelf, log: log, phrases: phrases)
    }

    @Test func theCollectionStandsUnderContinueWatchingAndThePluginsRowsLeadThePosters() async {
        let history = MemoryWatchHistory([
            WatchEntry(playable: .film(titleID: night.id), title: night, position: 600, duration: 5700, at: now),
            WatchEntry(playable: .film(titleID: "tt4154796"), title: Title(id: "tt4154796", kind: .film, name: "Endgame"), position: 0, duration: 7200,
                       watched: true, at: now.addingTimeInterval(-60))])
        let answer = ServerRows([plugins("new", bare(1, 3)), collection(bare(0, 2)), plugins("empty", [])])
        let liked = (0..<12).map { Title(id: "tt90000\($0 + 10)", kind: .film, name: "Like \($0)") }
        let home = home(FakeRows { answer }, related: FakeRelated { _ in RelatedTitles(similar: liked) }, history: history, list: MemoryMyList([friends]))
        await home.refreshRows(lastFocusOn: nil)
        #expect(home.collection?.name == "My collection" && home.titles(on: home.collection!)?.count == 2)
        #expect(home.topRow == .shelf(home.collection!.query))
        await home.refreshBecause(lastFocusOn: nil)
        #expect(home.shelves.map(\.name) == ["new", "Because you watched Endgame"])
        // Made again, the order is the same.
        await home.refreshRows(lastFocusOn: nil)
        #expect(home.shelves.first?.name == "new" && home.shelves.count == 2)
        await home.refreshContinuing()
        #expect(home.topRow == .continuing)
        // The last card of "Continue watching" went: the collection, under it, has the focus.
        await home.forget(home.continuing[0])
        let first = BrowseCard(row: .shelf(home.collection!.query), titleID: bare(0, 2)[0].id)
        #expect(home.heir(of: BrowseCard(row: .continuing, titleID: night.id), leaving: [night.id]) == first)
        #expect(home.top(from: BrowseCard(row: .list, titleID: friends.id)) == first)
        // And not where the list went, which stands under it.
        #expect(home.heir(of: BrowseCard(row: .list, titleID: "gone"), leaving: ["gone"])?.row == .list)
        let romanian = self.home(FakeRows { answer }, phrases: .romanian)
        await romanian.refreshRows(lastFocusOn: nil)
        #expect(romanian.collection?.name == "Colecția mea" && romanian.shelves.first?.name == "new")
    }

    @Test func aServerThatBringsNoRowsIsAskedForNoneAndNeitherIsOneOnAnotherPage() async {
        let before = home(nil)
        await before.refreshRows(lastFocusOn: nil)
        #expect(before.collection == nil && before.shelves.isEmpty)
        let rows = FakeRows { ServerRows([]) }
        let series = home(rows, page: .series)
        await series.refreshRows(lastFocusOn: nil)
        #expect(rows.asked == 0)
    }

    @Test func aRowIsNeverChangedUnderTheFocusAndOneThatCannotBeHadStays() async {
        let answer = Box<ServerRows?>(ServerRows([collection(bare(0, 2)), plugins("new", bare(1, 3)), plugins("old", bare(2, 2))]))
        let log = RecordingLog()
        let home = home(FakeRows {
            guard let rows = answer.value else { throw Failure("The server did not answer within 65 s.") }
            return rows
        }, log: log)
        await home.refreshRows(lastFocusOn: nil)
        let query = ShelfQuery(serversRow: "media/new"), focus = BrowseCard(row: .shelf(query), titleID: bare(1, 3)[1].id)
        // The row under the focus has another title and another place, and the one above it one more.
        answer.value = ServerRows([collection(bare(0, 3)), plugins("old", bare(2, 2)), plugins("new", bare(3, 1))])
        await home.refreshRows(lastFocusOn: focus)
        #expect(home.titles(on: home.collection!)?.count == 3 && home.rows[query]?.value == bare(1, 3))
        // It went, at the server: it stays too, until the focus is elsewhere.
        answer.value = ServerRows([collection(bare(0, 3))])
        await home.refreshRows(lastFocusOn: focus)
        #expect(home.shelves.map(\.name) == ["new"] && home.rows[query]?.value == bare(1, 3))
        // A server that cannot be asked, and a plugin that did not answer, take nothing away.
        answer.value = nil
        await home.refreshRows(lastFocusOn: nil)
        answer.value = ServerRows([collection(bare(0, 3))], isPartial: true)
        await home.refreshRows(lastFocusOn: nil)
        #expect(home.rows[query]?.value == bare(1, 3) && home.collection != nil)
        #expect(log.lines.contains("home: the server's rows could not be asked for: The server did not answer within 65 s."))
        answer.value = ServerRows([])
        await home.refreshRows(lastFocusOn: nil)
        #expect(home.collection == nil && home.rows[query] == nil && home.shelves.isEmpty)
    }

    /// A row of a hundred costs the catalogue the cards that were on the
    /// screen, each once.
    @Test func theCatalogueIsAskedForACardOnTheScreenAndForNoOther() async {
        let titles = bare(0, 100), asked = Recorder<String>()
        let answer = Box(ServerRows([collection(titles), plugins("new", [titles[0]], notHere: [titles[0].id])]))
        let home = home(FakeRows { answer.value },
                        catalogue: FakeCatalogue(onDetail: { title in
            asked.add(title.id)
            if title.id == titles[1].id { throw Failure("The server does not know this title.", .unknownTitle, from: .server) }
            if title.id == titles[2].id, asked.all.count < 5 { throw Failure("The server did not answer within 15 s.", .timedOut(seconds: 15), from: .server) }
            return TitleDetail(title: Title(id: title.id, kind: .film, name: "Described", poster: URL(string: "https://pictures.test/\(title.id)")))
        }))
        await home.refreshRows(lastFocusOn: nil)
        #expect(asked.all.isEmpty)
        let row = home.collection!
        home.focus(titles[0])
        for _ in 0..<2 { await home.describe(titles[0], on: row) }
        #expect(asked.all == [titles[0].id])
        // In both rows, under the focus, and after the row was asked for again.
        #expect(home.titles(on: row)?[0].poster != nil && home.titles(on: home.shelves[0])?[0].poster != nil && home.preview?.title.name == "Described")
        #expect(home.titles(on: row)?[3] == titles[3] && home.isNotHere(titles[0], on: home.shelves[0]) && !home.isNotHere(titles[0], on: row))
        answer.value = ServerRows([collection(Array(titles.prefix(99)))])
        await home.refreshRows(lastFocusOn: nil)
        #expect(home.titles(on: row)?.count == 99 && home.titles(on: row)?[0].poster != nil)
        // One it does not know keeps its name and is not asked for again; one it could not be asked for is.
        for _ in 0..<2 { for place in 1...2 { await home.describe(titles[place], on: row) } }
        #expect(asked.all == [0, 1, 2, 2].map { titles[$0].id })
        #expect(home.titles(on: row)?[1].name == "Film 1")
        // A card of the catalogue's own rows has its picture.
        await home.describe(titles[5], on: Shelf("Popular series", FakeCatalogue.popular(.series)))
        #expect(asked.all.count == 4)
    }

    /// A title the server's row says has nothing to play yet is drawn
    /// dimmed, and the preview says so of the card under the focus; one
    /// the server has since said came is not dimmed by the row read
    /// before that.
    @Test func aRowDimsTheTitlesItSaysHaveNothingToPlayUntilTheServerSaysOneCame() async {
        let titles = bare(1, 3), missing = MissingTitles()
        let answer = ServerRows([plugins("new", titles, notHere: [titles[1].id])])
        let home = BrowseModel(page: .home, catalogue: FakeCatalogue(), serversRows: FakeRows { answer }, history: MemoryWatchHistory(),
                               list: MemoryMyList(), missing: missing, log: RecordingLog())
        await home.refreshRows(lastFocusOn: nil)
        let row = home.shelves[0]
        #expect(titles.filter { home.isNotHere($0, on: row) } == [titles[1]])
        home.focus(titles[1], notHere: home.isNotHere(titles[1], on: row))
        #expect(home.preview == BrowseModel.Preview(title: titles[1], caption: nil, notHere: true))
        home.focus(titles[0])
        #expect(home.preview?.notHere == false)
        missing.came([titles[1].id])
        #expect(titles.filter { home.isNotHere($0, on: row) }.isEmpty)
    }

    @Test func onAServerWithNoCatalogueTheHomePageSaysSoOnlyOnceItKnowsThatTheServerBringsNoRows() async {
        let none = FakeCatalogue(onShelves: { _ in throw NoCatalogue() })
        let answer = Box(ServerRows([]))
        let home = home(FakeRows { answer.value }, catalogue: none)
        await home.lookForShelves()
        // The catalogue answered first: the server's own rows may still come, and the page waits for them.
        #expect(home.problem == nil)
        await home.refreshRows(lastFocusOn: nil)
        #expect(home.problemHeadline == "This server has no catalogue yet." && home.problem != nil)
        // With a collection the page has its rows, and says nothing of the catalogue.
        answer.value = ServerRows([collection(bare(0, 2))])
        await home.refreshRows(lastFocusOn: nil)
        #expect(home.problem == nil && home.notice == nil && home.collection != nil)
        // A server that brings no rows at all has nothing to wait for.
        let without = self.home(nil, catalogue: none)
        await without.lookForShelves()
        #expect(without.problem != nil)
    }

    @Test func thePageIsNotBareWithACollection() async {
        let home = home(FakeRows { [self] in ServerRows([collection(bare(0, 2))]) },
                        catalogue: FakeCatalogue(onShelf: { _ in throw Failure("The server did not answer within 15 s.") })
                            .naming([FakeCatalogue.popular(.series), FakeCatalogue.popular(.film)]))
        await home.lookForShelves()
        for shelf in home.shelves { await home.load(shelf) }
        #expect(home.problem != nil)
        await home.refreshRows(lastFocusOn: nil)
        #expect(home.problem == nil && home.preview?.title == bare(0, 2)[0])
    }

    /// Their titles have a picture only where their cards were on the screen.
    @Test func theAppleTVsHomeScreenIsLeftNoRowOfTheServers() async {
        let popular = friends, shelf = MemoryTopShelf()
        let home = home(FakeRows { [self] in ServerRows([collection(bare(0, 2)), plugins("new", bare(1, 2))]) },
                        catalogue: FakeCatalogue(onShelf: { _ in [popular] }).naming([FakeCatalogue.popular(.series), FakeCatalogue.popular(.film)]),
                        topShelf: shelf)
        await home.lookForShelves()
        await home.refreshRows(lastFocusOn: nil)
        for shelf in home.shelves { await home.load(shelf) }
        await home.refreshBecause(lastFocusOn: nil)
        await home.refreshContinuing()
        #expect(shelf.shelf()?.heading == "Popular series")
    }
}

private final class Box<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Value

    init(_ value: Value) { kept = value }

    var value: Value {
        get { lock.withLock { kept } }
        set { lock.withLock { kept = newValue } }
    }
}
