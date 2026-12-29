import Domain
import Foundation
@testable import Presentation
import TestSupport
import Testing

/// What the home page leaves for the Apple TV's own home screen.
@MainActor
@Suite struct TopShelfRowTests {
    private let now = Date(timeIntervalSince1970: 1_796_774_400) // 9 December 2026
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", poster: URL(string: "https://images.test/p/friends"),
                                backdrop: URL(string: "https://images.test/b/friends"))
    private let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner", backdrop: URL(string: "https://images.test/b/blade"))

    private func model(_ page: BrowsePage = .home, history: MemoryWatchHistory = MemoryWatchHistory(), charts: FakeCharts? = nil,
                       popular: [Title] = [], related: FakeRelated? = nil,
                       shelf: MemoryTopShelf, viewer: String? = nil, log: RecordingLog = RecordingLog()) -> BrowseModel {
        // The catalogue names its two popular rows, and the server says what there is to go on with:
        // here, what the history holds of plays that were left.
        let catalogue = FakeCatalogue(onShelf: { _ in popular }).naming([FakeCatalogue.popular(.series), FakeCatalogue.popular(.film)])
        return BrowseModel(page: page, catalogue: catalogue, charts: charts, related: related,
                           history: history, list: MemoryMyList(), next: NextTogether(keeping: FakeNext.left(in: history), profile: "ana", log: RecordingLog()), topShelf: shelf, log: log, viewer: viewer)
    }

    /// The catalogue's popular row, which stands under the tiles.
    private func popular(_ count: Int) -> [Title] {
        (0..<count).map { Title(id: "tt3\($0)", kind: .series, name: "Popular \($0)", poster: URL(string: "https://images.test/p/3\($0)")) }
    }

    /// What the home page finds out before it knows its first row.
    private func settle(_ home: BrowseModel) async {
        await home.lookForShelves()
        await home.loadServices()
        await home.refreshBecause(lastFocusOn: nil)
    }

    private var watching: MemoryWatchHistory {
        let episode = Episode(seriesID: friends.id, season: 10, number: 12, name: "The One with Phoebe's Wedding",
                              still: URL(string: "https://images.test/still/friends-10-12"))
        return MemoryWatchHistory([
            WatchEntry(playable: episode.playable, title: friends, episode: episode, position: 420, duration: 1620, at: now.addingTimeInterval(-1800)),
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 600, duration: 7000, at: now.addingTimeInterval(-3600)),
        ])
    }

    private func chart(_ series: Int, _ films: Int, notHere: Set<String> = []) -> ChartTitles {
        ChartTitles(series: (0..<series).map { Title(id: "tt1\($0)", kind: .series, name: "Series \($0)", poster: URL(string: "https://images.test/p/1\($0)")) },
                    films: (0..<films).map { Title(id: "tt2\($0)", kind: .film, name: "Film \($0)") }, notHere: notHere)
    }

    @Test func whatIsBeingWatchedIsLeftAsTheAppsRowHasItAndAPressPlaysIt() async {
        let shelf = MemoryTopShelf()
        let log = RecordingLog()
        let home = model(history: watching, shelf: shelf, log: log)
        #expect(shelf.left.isEmpty)
        await home.refreshContinuing()
        #expect(shelf.left == [TopShelf(heading: "Continue watching", shape: .wide, cards: [
            TopShelfCard(opens: .play(.episode(seriesID: friends.id, season: 10, number: 12)), line: "Friends · S10 · E12 · 20 min left",
                         picture: URL(string: "https://images.test/still/friends-10-12"), fraction: 420.0 / 1620.0),
            TopShelfCard(opens: .play(.film(titleID: film.id)), line: "Blade Runner · 1 h 47 min left",
                         picture: film.backdrop, fraction: 600.0 / 7000.0),
        ])])
        #expect(log.lines.contains("top shelf: 2 to continue watching left for the Apple TV's home screen"))
        // The same row again is not left again.
        await home.refreshContinuing()
        #expect(shelf.left.count == 1)
        #expect(log.lines.filter { $0.hasPrefix("top shelf:") }.count == 1)
    }

    @Test func withMoreThanOneProfileTheHeadingSaysWhoseItIs() async {
        let shelf = MemoryTopShelf()
        let home = model(history: watching, shelf: shelf, viewer: "Ana")
        await home.refreshContinuing()
        #expect(shelf.shelf()?.heading == home.continueHeading)
        #expect(home.continueHeading.contains("Ana"))
    }

    @Test func aPlayThatMovedIsLeftAnew() async {
        let shelf = MemoryTopShelf()
        let history = watching
        let home = model(history: history, shelf: shelf)
        await home.refreshContinuing()
        // The film is played to the end, as on leaving the app after it.
        history.record(WatchEntry(playable: .film(titleID: film.id), title: film, position: 0, duration: 7000, watched: true, at: now))
        await home.refreshContinuing()
        #expect(shelf.left.count == 2)
        #expect(shelf.shelf()?.cards.map(\.line) == ["Friends · S10 · E12 · 20 min left"])
    }

    @Test func withNothingToContinueThePagesFirstRowOfPostersIsLeft() async {
        let shelf = MemoryTopShelf()
        let log = RecordingLog()
        let lists = chart(3, 2)
        let home = model(charts: FakeCharts { _ in lists }, popular: popular(3), shelf: shelf, log: log)
        await home.refreshContinuing()
        // Which row is the first is not known yet, and then that row has not come: nothing is left.
        #expect(shelf.left.isEmpty)
        await settle(home)
        #expect(shelf.left.isEmpty)
        let first = home.visibleShelves[0]
        await home.load(first)
        let left = shelf.shelf()
        #expect(left?.heading == "Popular series" && left?.shape == .posters)
        #expect(left?.cards.map(\.line) == ["Popular 0", "Popular 1", "Popular 2"])
        #expect(left?.cards.first == TopShelfCard(opens: .title(id: "tt30", isSeries: true), line: "Popular 0",
                                                  picture: URL(string: "https://images.test/p/30")))
        #expect(log.lines.contains("top shelf: 3 of \"Popular series\", with nothing to continue watching left for the Apple TV's home screen"))
    }

    @Test func withNothingToContinueTheTitlesLikeWhatWasFinishedLastAreLeft() async {
        let shelf = MemoryTopShelf()
        let film = film
        let history = MemoryWatchHistory([WatchEntry(playable: .film(titleID: film.id), title: film, position: 0, duration: 7000, watched: true, at: now)])
        let like = popular(5)
        let home = model(history: history, popular: popular(3), related: FakeRelated { _ in RelatedTitles(similar: like, notHere: ["tt31"]) }, shelf: shelf)
        await home.refreshContinuing()
        await settle(home)
        #expect(shelf.shelf()?.heading == "Because you watched Blade Runner")
        // Without the one that has nothing to play.
        #expect(shelf.shelf()?.cards.map(\.line) == ["Popular 0", "Popular 2", "Popular 3", "Popular 4"])
    }

    @Test func theFirstRowIsWaitedForRatherThanAnotherLeftInItsPlace() async {
        let shelf = MemoryTopShelf()
        let home = model(popular: popular(2), shelf: shelf)
        await home.refreshContinuing()
        await settle(home)
        // The second row came first.
        await home.load(home.visibleShelves[1])
        #expect(shelf.left.isEmpty)
        await home.load(home.visibleShelves[0])
        #expect(shelf.left.count == 1 && shelf.shelf()?.heading == home.visibleShelves[0].name)
    }

    @Test func noMoreThanTenPostersAndEightWideCardsAreLeft() async {
        let shelf = MemoryTopShelf()
        let home = model(popular: popular(18), shelf: shelf)
        await settle(home)
        await home.load(home.visibleShelves[0])
        await home.refreshContinuing()
        #expect(shelf.shelf()?.cards.count == 10)

        let items = (1...12).map { number in
            ContinueItem(intent: PlayIntent(title: Title(id: "tt\(number)", kind: .film, name: "Film \(number)")), fraction: 0, caption: "")
        }
        let row = TopShelf(heading: "Continue watching", continuing: items)
        #expect(row.cards.count == 8)
        // Not begun: no line across the card; no caption: the name alone.
        #expect(row.cards[0] == TopShelfCard(opens: .play(.film(titleID: "tt1")), line: "Film 1"))
    }

    @Test func onlyTheHomePageLeavesARow() async {
        let shelf = MemoryTopShelf()
        let lists = chart(3, 2)
        let series = model(.series, history: watching, charts: FakeCharts { _ in lists }, shelf: shelf)
        await series.refreshContinuing()
        await series.load(series.visibleShelves[0])
        #expect(shelf.left.isEmpty)
    }

    @Test func whenWhatWasWatchedIsForgottenTheFirstRowTakesItsPlace() async {
        let shelf = MemoryTopShelf()
        let history = watching
        let home = model(history: history, popular: popular(3), shelf: shelf)
        await settle(home)
        await home.load(home.visibleShelves[0])
        await home.refreshContinuing()
        #expect(shelf.shelf()?.shape == .wide)
        for item in home.continuing { await home.forget(item) }
        #expect(shelf.shelf()?.shape == .posters)
    }
}
