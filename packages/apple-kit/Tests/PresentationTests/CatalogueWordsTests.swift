import Domain
import Foundation
import Phrasebook
import Presentation
import Testing

/// What a page says of a season and of an episode, on any device.
@Suite struct CatalogueWordsTests {
    private let english = Phrasebook.english
    private let romanian = Phrasebook.of(.romanian, on: .mac)
    /// Noon, so that the day is the same day wherever the test runs.
    private let aired = Date(timeIntervalSince1970: 1_083_844_800)

    @Test func aSeasonIsCalledByItsNumberAndTheCataloguesSeasonNoughtSpecials() {
        #expect(Season(number: 3, episodes: []).label(in: english.title) == "Season 3")
        #expect(Season(number: 0, episodes: []).label(in: english.title) == "Specials")
        #expect(Season(number: 0, episodes: []).label(in: romanian.title) == romanian.title.specials)
    }

    @Test func anEpisodeTheCatalogueHasNoNameForIsCalledByItsNumber() {
        let named = Episode(seriesID: "tt0108778", season: 1, number: 4, name: "The One With the Cake")
        let unnamed = Episode(seriesID: "tt0108778", season: 1, number: 4)
        #expect(named.displayName(in: english.title) == "The One With the Cake")
        #expect(unnamed.displayName(in: english.title) == "Episode 4")
    }

    @Test func anEpisodeStillToComeSaysWhenItAirsAndOneThatAiredItsDay() {
        let episode = Episode(seriesID: "tt0108778", season: 10, number: 17, aired: aired)
        let day = english.shortDay(aired)
        #expect(episode.airedText(in: english, now: aired.addingTimeInterval(86_400)) == day)
        #expect(episode.airedText(in: english, now: aired.addingTimeInterval(-86_400)) == "Airs \(day)")
        #expect(Episode(seriesID: "tt0108778", season: 10, number: 18).airedText(in: english) == nil)
    }
}
