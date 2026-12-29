import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct WatchedModelTests {
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private let ultron = Title(id: "tt2395427", kind: .film, name: "Avengers: Age of Ultron")
    private let endgame = Title(id: "tt4154796", kind: .film, name: "Avengers: Endgame")

    private func film(_ title: Title, at seconds: Double) -> WatchEntry {
        WatchEntry(playable: .film(titleID: title.id), title: title, position: 0, duration: 7200, watched: true, at: Date(timeIntervalSince1970: seconds))
    }

    private var catalogue: FakeCatalogue { FakeCatalogue() }

    /// What this device has played: it names a film the server's
    /// catalogue has no name for, and says nothing of what was finished.
    private var history: MemoryWatchHistory {
        MemoryWatchHistory([film(endgame, at: 100), film(ultron, at: 900)])
    }

    /// What a press does, as a server says what was finished: the one finished last first.
    private func next(_ watched: @escaping @Sendable () async throws -> [Title]) -> NextTogether {
        NextTogether(keeping: FakeNext(watched: watched), profile: "ana", log: RecordingLog())
    }

    @Test func thePageIsWhatTheServerSaysWasFinished() async {
        let log = RecordingLog()
        let model = WatchedModel(history: history, next: next { [ultron, friends, endgame] in [ultron, friends, endgame] }, log: log)
        #expect(model.heading == "Watched")
        // Nothing is read from this device's history in the server's place.
        #expect(model.watched.isEmpty && !model.isSettled)
        await model.refresh()
        #expect(model.isSettled)
        #expect(model.watched.films == [ultron, endgame] && model.watched.series == [friends])
        #expect(model.watched.newest == [ultron, friends, endgame])
        #expect(model.summary == "2 films, 1 series")
        #expect(log.lines == ["watched: 2 film(s) and 1 series finished"])
        // Read again with nothing changed: said once.
        await model.refresh()
        #expect(log.lines.count == 1)
    }

    @Test func aServerThatSaysNoneOfItLeavesThePageEmptyAndTheHeadingNamesTheViewer() async {
        // A server with no such ways, and one that has no catalogue to say it from:
        // what this device played is not read in their place.
        let none = WatchedModel(history: history, log: RecordingLog(), viewer: "Ana", phrases: .romanian)
        await none.refresh()
        #expect(none.heading == "Văzute de Ana")
        #expect(none.isSettled && none.watched.isEmpty && none.summary.isEmpty)
        let keyless = WatchedModel(history: history, next: next { throw NoCatalogue() }, log: RecordingLog())
        await keyless.refresh()
        #expect(keyless.isSettled && keyless.watched.isEmpty)
        #expect(WatchedTile(of: keyless.watched) == nil)
    }

    @Test func theHomePagesTileIsOfWhatWasFinishedAndIsNotChangedUnderTheFocus() async {
        let log = RecordingLog()
        let keeping = FakeNext(watched: { [ultron, friends, endgame] in [ultron, friends, endgame] })
        let said = NextTogether(keeping: keeping, profile: "ana", log: RecordingLog())
        let home = BrowseModel(page: .home, catalogue: catalogue, history: history, list: MemoryMyList(), next: said, log: log)
        #expect(home.watched == nil && !home.hasTiles)
        await home.refreshWatched(lastFocusOn: nil)
        let tile = try! #require(home.watched)
        #expect(tile.films == 2 && tile.series == 1)
        #expect(tile.leadNames == "Avengers: Age of Ultron · Friends · Avengers: Endgame")
        #expect(home.hasTiles && home.topRow == .tiles)
        // The tile is the row's first card: the tabs stay over it, Menu from further down goes to it,
        // and it takes the focus when the last card of "Continue watching" went.
        #expect(tile.card == BrowseCard(row: .tiles, titleID: WatchedTile.cardID) && home.showsTabs(lastFocusOn: tile.card))
        #expect(home.top(from: BrowseCard(row: .list, titleID: "tt1")) == tile.card)
        #expect(home.heir(of: BrowseCard(row: .continuing, titleID: "tt1"), leaving: ["tt1"]) == tile.card)
        #expect(log.lines.contains("home: 2 film(s) and 1 series finished, behind the tile \"Watched\""))
        // The focus on it: the preview is its page's, and no trailer plays.
        home.focus(tile)
        #expect(home.preview?.watched == tile)
        #expect(home.preview?.title == ultron)
        #expect(home.preview?.trailerTitle == nil)
        // Something finished since, while the focus was last on a tile: the row stays as it is.
        let war = Title(id: "tt4154756", kind: .film, name: "Avengers: Infinity War")
        keeping.says(watched: { [ultron, friends, endgame] in [war, ultron, friends, endgame] })
        await home.refreshWatched(lastFocusOn: tile.card)
        #expect(home.watched == tile)
        await home.refreshWatched(lastFocusOn: BrowseCard(row: .list, titleID: "tt1"))
        #expect(home.watched?.films == 3)
        // Another page has no such tile.
        let series = BrowseModel(page: .series, catalogue: catalogue, history: history, list: MemoryMyList(), next: said, log: RecordingLog())
        await series.refreshWatched(lastFocusOn: nil)
        #expect(series.watched == nil)
        // And a server that says none of it has none: this device's history is not read in its place.
        let none = BrowseModel(page: .home, catalogue: catalogue, history: history, list: MemoryMyList(), log: RecordingLog())
        await none.refreshWatched(lastFocusOn: nil)
        #expect(none.watched == nil && !none.hasTiles)
    }

    /// Where the server keeps the plays of its people, the home page has
    /// the tile of their history after the one of what was finished, also
    /// while nothing was: the focus on it shows its page's name over the
    /// picture that was there, and no trailer plays.
    @Test func theHomePageHasTheTileOfTheHistoryWhereTheServerKeepsOne() async {
        let history = history
        let said = next { [ultron, friends, endgame] in [ultron, friends, endgame] }
        let none = BrowseModel(page: .home, catalogue: catalogue, history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        #expect(!none.hasHistoryTile && !none.hasTiles)
        let home = BrowseModel(page: .home, catalogue: catalogue, history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog(), keepsAHistory: true)
        #expect(home.hasHistoryTile && home.hasTiles && home.watched == nil)
        home.focusHistoryTile()
        #expect(home.preview?.history == true && home.preview?.trailerTitle == nil && home.preview?.watched == nil)
        // With something finished, the two tiles are two cards, and the picture behind the history's is the one that was there.
        let both = BrowseModel(page: .home, catalogue: catalogue, history: history, list: MemoryMyList(), next: said, log: RecordingLog(), keepsAHistory: true)
        await both.refreshWatched(lastFocusOn: nil)
        let tile = try! #require(both.watched)
        #expect(tile.card != BrowseModel.historyCard && BrowseModel.historyCard.row == .tiles)
        both.focus(tile)
        both.focusHistoryTile()
        #expect(both.preview?.history == true && both.preview?.title == ultron && both.preview?.watched == nil)
        both.focus(tile)
        #expect(both.preview?.history == false && both.preview?.watched == tile)
        // Another page has no such tile.
        let series = BrowseModel(page: .series, catalogue: catalogue, history: history, list: MemoryMyList(), log: RecordingLog(), keepsAHistory: true)
        #expect(!series.hasHistoryTile)
    }
}
