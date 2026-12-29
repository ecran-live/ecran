import Domain
import Foundation
import Testing

@Suite struct TitleDetailTests {
    private let series = Title(id: "tt0108778", kind: .series, name: "Friends")

    private func episode(_ season: Int, _ number: Int, aired: Date? = nil) -> Episode {
        Episode(seriesID: series.id, season: season, number: number, aired: aired)
    }

    @Test func seasonsComeInOrderWithTheSpecialsLast() {
        let detail = TitleDetail(title: series, episodes: [
            episode(0, 1), episode(10, 2), episode(2, 1), episode(10, 1), episode(1, 3), episode(1, 1),
        ])
        #expect(detail.seasons.map(\.number) == [1, 2, 10, 0])
        #expect(detail.seasons[0].episodes.map(\.number) == [1, 3])
        #expect(detail.seasons[2].episodes.map(\.number) == [1, 2])
        #expect(detail.seasons[3].isSpecials)
    }

    @Test func aFilmHasNoSeasons() {
        #expect(TitleDetail(title: Title(id: "tt0083658", kind: .film, name: "Blade Runner")).seasons.isEmpty)
    }

    @Test func anEpisodeNamesWhatTheServerIsAskedFor() {
        #expect(episode(10, 1).playable == .episode(seriesID: "tt0108778", season: 10, number: 1))
        #expect(episode(10, 1).id == "10:1")
    }

    @Test func anEpisodeWithoutADateCountsAsAired() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(episode(1, 1).hasAired(by: now))
        #expect(episode(1, 1, aired: now.addingTimeInterval(-60)).hasAired(by: now))
        #expect(!episode(1, 1, aired: now.addingTimeInterval(60)).hasAired(by: now))
    }

    @Test(arguments: [("tt0108778", true), ("tt1", true), ("tt", false), ("kitsu:123", false), ("tt12a", false), ("", false)])
    func onlyIMDbIdsAreServable(id: String, servable: Bool) {
        #expect(Title.isServable(id: id) == servable)
    }

    @Test func anEpisodeIsCalledByItsPlaceInTheSeries() {
        #expect(episode(10, 1).place == "S10 · E1")
        #expect(episode(0, 3).place == "Special 3")
        #expect(episode(10, 1).heading(in: series) == "Friends · S10 · E1")
        #expect(episode(10, 1).heading(in: Title(id: "tt0108778", kind: .series, name: "")) == "S10 · E1")
        #expect(PlayIntent(title: series, episode: episode(10, 1)).heading == "Friends · S10 · E1")
        #expect(PlayIntent(title: Title(id: "tt0083658", kind: .film, name: "Blade Runner")).playable == .film(titleID: "tt0083658"))
    }
}
