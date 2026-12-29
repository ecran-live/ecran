import Domain
import Foundation
@testable import Presentation
import Testing

/// What a play on another device becomes in this Apple TV's history.
@Suite struct ElsewhereRuleTests {
    private let at = Date(timeIntervalSince1970: 1_797_000_000)
    private let ultron = Title(id: "tt2395427", kind: .film, name: "Avengers: Age of Ultron", year: "2015", poster: URL(string: "https://img.test/u.jpg"))
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private var film: Playable { .film(titleID: ultron.id) }
    private var first: Episode { Episode(seriesID: friends.id, season: 10, number: 1, name: "One") }

    private func finished(_ playable: Playable) -> PlayedElsewhere {
        PlayedElsewhere(playable: playable, name: "as Trakt names it", state: .finished, at: at)
    }

    private func left(_ part: Double, runtime: Double?) -> PlayedElsewhere {
        PlayedElsewhere(playable: film, name: "x", state: .left(part: part, runtime: runtime), at: at)
    }

    @Test func aFilmFinishedElsewhereIsFinishedHereWithTheCataloguesTitleAndItsTime() {
        let verdict = ElsewhereRule.verdict(on: finished(film), local: nil, detail: TitleDetail(title: ultron))
        #expect(verdict == .keep(WatchEntry(playable: film, title: ultron, position: 0, duration: 0, watched: true, at: at)))
    }

    @Test func whatThisAppleTVKnowsAsLatelyOrLaterStands() {
        let own = WatchEntry(playable: film, title: ultron, position: 0, duration: 8478, watched: true, at: at.addingTimeInterval(-3))
        #expect(ElsewhereRule.verdict(on: finished(film), local: own, detail: TitleDetail(title: ultron)) == .knownHere,
                "its own play, come back from the service a moment after it was told")
        let later = WatchEntry(playable: film, title: ultron, position: 600, duration: 8478, at: at.addingTimeInterval(900))
        #expect(ElsewhereRule.verdict(on: finished(film), local: later, detail: TitleDetail(title: ultron)) == .knownHere)
    }

    @Test func anOlderPlaceHereGivesWayAndKeepsWhatWasKnownOfTheFile() {
        let older = WatchEntry(playable: film, title: ultron, position: 600, duration: 8478, at: at.addingTimeInterval(-86400), release: "A.Release")
        #expect(ElsewhereRule.verdict(on: finished(film), local: older, detail: TitleDetail(title: ultron))
            == .keep(WatchEntry(playable: film, title: ultron, position: 0, duration: 8478, watched: true, at: at, release: "A.Release")))
    }

    @Test func anEpisodeIsKeptWithTheCataloguesOwnAndOneItDoesNotListIsNotKept() {
        let detail = TitleDetail(title: friends, episodes: [first])
        #expect(ElsewhereRule.verdict(on: finished(first.playable), local: nil, detail: detail)
            == .keep(WatchEntry(playable: first.playable, title: friends, episode: first, position: 0, duration: 0, watched: true, at: at)))
        #expect(ElsewhereRule.verdict(on: finished(.episode(seriesID: friends.id, season: 10, number: 99)), local: nil, detail: detail) == .notListed)
    }

    @Test func aPlaceIsSecondsOfTheFilesOwnLengthWhereItPlayedHereElseOfTheServicesRuntime() {
        let detail = TitleDetail(title: ultron)
        #expect(ElsewhereRule.verdict(on: left(0.5, runtime: 8460), local: nil, detail: detail)
            == .keep(WatchEntry(playable: film, title: ultron, position: 4230, duration: 8460, at: at)))
        let older = WatchEntry(playable: film, title: ultron, position: 100, duration: 8478, at: at.addingTimeInterval(-86400), release: "A.Release")
        #expect(ElsewhereRule.verdict(on: left(0.5, runtime: 8460), local: older, detail: detail)
            == .keep(WatchEntry(playable: film, title: ultron, position: 4239, duration: 8478, at: at, release: "A.Release")))
    }

    @Test func aPlaceWithNothingToCountItAgainstOrTooEarlyToMatterIsNotKept() {
        let detail = TitleDetail(title: ultron)
        #expect(ElsewhereRule.verdict(on: left(0.5, runtime: nil), local: nil, detail: detail) == .noPlace)
        #expect(ElsewhereRule.verdict(on: left(0.002, runtime: 8460), local: nil, detail: detail) == .noPlace)
    }

    @Test func aPlaceInTheCreditsIsAFinishedPlayByThisAppsOwnRule() {
        #expect(ElsewhereRule.verdict(on: left(0.99, runtime: 8460), local: nil, detail: TitleDetail(title: ultron))
            == .keep(WatchEntry(playable: film, title: ultron, position: 0, duration: 8460, watched: true, at: at)))
    }
}
