import Domain
import Foundation
import Testing

@Suite struct NextFilmTests {
    private static let films = ["The Avengers", "Age of Ultron", "Infinity War", "Endgame", "Doomsday"].enumerated().map {
        Title(id: "tt\($0.offset + 1)", kind: .film, name: $0.element)
    }

    private static func at(_ seconds: Double) -> Date { Date(timeIntervalSince1970: seconds) }

    @Test func itIsTheFilmAfterTheOneFinishedLast() {
        // Endgame was finished days ago, Age of Ultron today: the one
        // after Age of Ultron, not the one after the latest film seen.
        let next = NextFilm.next(in: Self.films, finished: ["tt4": Self.at(100), "tt2": Self.at(900)])
        #expect(next?.name == "Infinity War")
    }

    @Test func aFilmFinishedAlreadyIsPassedOver() {
        let next = NextFilm.next(in: Self.films, finished: ["tt2": Self.at(900), "tt3": Self.at(200), "tt4": Self.at(100)])
        #expect(next?.name == "Doomsday")
    }

    @Test func noneWhereNothingOfTheCollectionWasFinishedOrNothingFollows() {
        #expect(NextFilm.next(in: Self.films, finished: [:]) == nil)
        #expect(NextFilm.next(in: Self.films, finished: ["tt99": Self.at(5)]) == nil)
        #expect(NextFilm.next(in: Self.films, finished: ["tt5": Self.at(5)]) == nil)
        #expect(NextFilm.next(in: [], finished: ["tt5": Self.at(5)]) == nil)
    }
}
