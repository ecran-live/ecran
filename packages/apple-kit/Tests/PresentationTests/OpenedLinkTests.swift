import Domain
import Foundation
@testable import Presentation
import TestSupport
import Testing

/// A card of the Apple TV's home screen names an id; what it opens has
/// the title as this Apple TV remembers it.
@Suite struct OpenedLinkTests {
    private let now = Date(timeIntervalSince1970: 1_796_774_400)
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", backdrop: URL(string: "https://images.test/b/friends"))
    private let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
    private let jojo = Title(id: "tt2359704", kind: .series, name: "JoJo's Bizarre Adventure")

    private var history: MemoryWatchHistory {
        let episode = Episode(seriesID: friends.id, season: 10, number: 12, name: "The One with Phoebe's Wedding")
        return MemoryWatchHistory([
            WatchEntry(playable: episode.playable, title: friends, episode: episode, position: 420, duration: 1620, at: now),
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 600, duration: 7000, at: now.addingTimeInterval(-60)),
        ])
    }

    @Test func aPlayHasTheTitleAndTheEpisodeAsTheHistoryKeptThem() {
        let opened = OpenedLink(.play(.episode(seriesID: friends.id, season: 10, number: 12)), history: history, list: MemoryMyList())
        guard case .play(let intent) = opened else { Issue.record("not a play"); return }
        #expect(intent.title == friends && intent.episode?.name == "The One with Phoebe's Wedding")
        #expect(intent.row == nil && !intent.fromStart)
        #expect(opened.logName == "play tt0108778 S10 · E12")
        #expect(OpenedLink(.play(.film(titleID: film.id)), history: history, list: MemoryMyList()) == .play(PlayIntent(title: film)))
    }

    @Test func theNextEpisodeOfASeriesHasItsSeriesFromTheEpisodeBeforeIt() {
        // Nothing was played of S10E13: the series is known, the episode by its place.
        let opened = OpenedLink(.play(.episode(seriesID: friends.id, season: 10, number: 13)), history: history, list: MemoryMyList())
        #expect(opened == .play(PlayIntent(title: friends, episode: Episode(seriesID: friends.id, season: 10, number: 13))))
    }

    @Test func aSeriesOnTheListAloneHasItsTitleFromTheList() {
        let opened = OpenedLink(.play(.episode(seriesID: jojo.id, season: 6, number: 13)), history: history, list: MemoryMyList([jojo]))
        #expect(opened == .play(PlayIntent(title: jojo, episode: Episode(seriesID: jojo.id, season: 6, number: 13))))
        #expect(OpenedLink(.title(id: jojo.id, isSeries: true), history: history, list: MemoryMyList([jojo])) == .title(jojo))
    }

    @Test func aTitleThisAppleTVDoesNotRememberIsItsIdAlone() {
        let opened = OpenedLink(.title(id: "tt4154796", isSeries: false), history: MemoryWatchHistory(), list: MemoryMyList())
        #expect(opened == .title(Title(id: "tt4154796", kind: .film, name: "")))
        #expect(opened.logName == "the page of tt4154796")
        #expect(OpenedLink(.play(.film(titleID: "tt4154796")), history: MemoryWatchHistory(), list: MemoryMyList())
            == .play(PlayIntent(title: Title(id: "tt4154796", kind: .film, name: ""))))
    }
}
