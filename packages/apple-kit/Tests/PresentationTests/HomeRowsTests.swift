import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The home page's rows of the titles like what was finished last.
@MainActor
@Suite struct HomeRowsTests {
    private let now = Date(timeIntervalSince1970: 1_797_120_000) // 13 December 2026
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private let endgame = Title(id: "tt4154796", kind: .film, name: "Avengers: Endgame")
    private let jojo = Title(id: "tt2359704", kind: .series, name: "JoJo")
    private let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")

    private func model(_ page: BrowsePage = .home, history: MemoryWatchHistory = MemoryWatchHistory(), list: MemoryMyList = MemoryMyList(),
                       catalogue: FakeCatalogue = FakeCatalogue(), related: FakeRelated? = nil,
                       missing: MissingTitles? = nil, log: RecordingLog = RecordingLog()) -> BrowseModel {
        // A server says what there is to go on with: here, what the history holds of plays that were left.
        return BrowseModel(page: page, catalogue: catalogue, related: related, history: history, list: list,
                           next: NextTogether(keeping: FakeNext.left(in: history), profile: "ana", log: RecordingLog()), missing: missing, log: log)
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
        await home.refreshBecause(lastFocusOn: BrowseCard(row: .tiles, titleID: WatchedTile.cardID))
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
