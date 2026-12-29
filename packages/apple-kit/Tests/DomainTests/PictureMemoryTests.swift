import Domain
import Foundation
import Testing

@Suite struct PictureMemoryTests {
    private func request(release: String, episode: Bool) -> PlaybackRequest {
        let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: release,
                            url: URL(string: "https://server.test/e1.token/file/a"))
        return episode
            ? PlaybackRequest(playable: .episode(seriesID: "tt0108778", season: 10, number: 2), row: row, heading: "Friends · S10 · E2",
                              episode: Episode(seriesID: "tt0108778", season: 10, number: 2))
            : PlaybackRequest(playable: .film(titleID: "tt0083658"), row: row, heading: "Blade Runner")
    }

    @Test func theSameReleaseOrAnotherEpisodeOfTheSeriesIsAskedForAheadAndNothingElse() {
        let film = RememberedPicture(framesPerSecond: 24000.0 / 1001, release: "Blade.Runner.1982.1080p")
        #expect(DisplayRequest(remembered: film, for: request(release: "Blade.Runner.1982.1080p", episode: false))
            == DisplayRequest(hertz: 24000.0 / 1001, range: .standard))
        #expect(DisplayRequest(remembered: film, for: request(release: "Blade.Runner.1982.PAL.DVDRip", episode: false)) == nil)
        let series = RememberedPicture(framesPerSecond: 25, release: "Friends.S10E01.1080p")
        #expect(DisplayRequest(remembered: series, for: request(release: "Friends.S10E02.1080p", episode: true))?.hertz == 25)
        #expect(DisplayRequest(remembered: nil, for: request(release: "Friends.S10E02.1080p", episode: true)) == nil)
        // A rate no set has a mode for asks nothing, and a film remembered without its release is not taken for this one.
        #expect(DisplayRequest(remembered: RememberedPicture(framesPerSecond: 12.5, release: "Friends.S10E01.1080p"),
                               for: request(release: "Friends.S10E02.1080p", episode: true)) == nil)
        #expect(DisplayRequest(remembered: RememberedPicture(framesPerSecond: 25, release: nil),
                               for: request(release: "Blade.Runner.1982.1080p", episode: false)) == nil)
    }
}
