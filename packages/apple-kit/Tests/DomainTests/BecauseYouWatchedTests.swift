import Domain
import Foundation
import Testing

@Suite struct BecauseYouWatchedTests {
    private static let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private static let endgame = Title(id: "tt4154796", kind: .film, name: "Avengers: Endgame")
    private static let jojo = Title(id: "tt2359704", kind: .series, name: "JoJo")
    private static let ultron = Title(id: "tt2395427", kind: .film, name: "Avengers: Age of Ultron")
    private static let dune = Title(id: "tt1160419", kind: .film, name: "Dune")

    private static func film(_ title: Title, watched: Bool, at seconds: Double) -> WatchEntry {
        WatchEntry(playable: .film(titleID: title.id), title: title, position: watched ? 0 : 600, duration: 7200,
                   watched: watched, at: Date(timeIntervalSince1970: seconds))
    }

    private static func episode(_ series: Title, _ number: Int, watched: Bool, at seconds: Double) -> WatchEntry {
        WatchEntry(playable: .episode(seriesID: series.id, season: 1, number: number), title: series,
                   episode: Episode(seriesID: series.id, season: 1, number: number),
                   position: watched ? 0 : 300, duration: 1300, watched: watched, at: Date(timeIntervalSince1970: seconds))
    }

    private static func like(_ count: Int, from first: Int = 0) -> [Title] {
        (first..<first + count).map { Title(id: "tt90000\(String(format: "%02d", $0))", kind: .film, name: "Like \($0)") }
    }

    @Test func theRowsAreOfTheTitlesFinishedLastNewestFirstEachOnceAndAtMostThree() {
        let entries = [
            Self.episode(Self.friends, 1, watched: true, at: 100),
            Self.episode(Self.friends, 2, watched: true, at: 500),
            Self.film(Self.endgame, watched: true, at: 400),
            Self.episode(Self.jojo, 5, watched: true, at: 300),
            Self.film(Self.dune, watched: true, at: 200),
            // Begun and not finished: it is in "Continue watching", and seeds nothing.
            Self.film(Self.ultron, watched: false, at: 900),
            // A file played by its address is no title.
            WatchEntry(playable: .film(titleID: "address:friends.mkv"), position: 0, duration: 1600, watched: true,
                       at: Date(timeIntervalSince1970: 950)),
        ]
        #expect(BecauseYouWatched.seeds(from: entries) == [Self.friends, Self.endgame, Self.jojo])
        #expect(BecauseYouWatched.seeds(from: []).isEmpty)
        #expect(BecauseYouWatched.seeds(from: [Self.film(Self.ultron, watched: false, at: 1)]).isEmpty)
    }

    @Test func aRowHoldsTheTitlesLikeItWithoutWhatHasNothingToPlayWhatIsKnownAndWhatARowAboveShows() {
        let similar = Self.like(16)
        let related = RelatedTitles(similar: [Self.endgame] + similar, notHere: [similar[1].id])
        let row = BecauseYouWatched.row(for: Self.endgame, of: related, known: [similar[2].id], above: [similar[3].id])
        #expect(row?.map(\.id) == ([similar[0]] + similar[4..<15]).map(\.id))
        #expect(row?.count == BecauseYouWatched.rowHolds)
    }

    @Test func aRowWithTooFewLeftIsNoRow() {
        let similar = Self.like(5)
        let related = RelatedTitles(similar: similar)
        #expect(BecauseYouWatched.row(for: Self.endgame, of: related, known: [], above: [])?.count == 5)
        #expect(BecauseYouWatched.row(for: Self.endgame, of: related, known: [similar[0].id, similar[1].id], above: []) == nil)
        #expect(BecauseYouWatched.row(for: Self.endgame, of: RelatedTitles(), known: [], above: []) == nil)
        // The collection's films are the title's own page's to show.
        let collected = RelatedTitles(collection: .init(name: "The Avengers Collection", films: Self.like(6, from: 50)), similar: Self.like(3))
        #expect(BecauseYouWatched.row(for: Self.endgame, of: collected, known: [], above: []) == nil)
    }
}
