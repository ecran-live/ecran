import Domain
import Foundation
@testable import Presentation
import Testing

/// The sitting outlives each episode's player.
@MainActor
@Suite struct SittingKeeperTests {
    private let chosen = Date(timeIntervalSince1970: 1_000_000)

    private func episode(_ number: Int) -> Playable { .episode(seriesID: "tt0944947", season: 1, number: number) }
    private func after(minutes: Double) -> Date { chosen.addingTimeInterval(minutes * 60) }

    @Test func episodesThatFollowByThemselvesAreOneSittingAndTheThirdEndAsks() {
        let keeper = SittingKeeper { true }
        #expect(!keeper.begins(episode(1), at: chosen))
        #expect(!keeper.isDue(at: after(minutes: 55)))
        keeper.goesOnByItself(to: episode(2))
        #expect(keeper.begins(episode(2), at: after(minutes: 55)))
        #expect(!keeper.isDue(at: after(minutes: 110)))
        keeper.goesOnByItself(to: episode(3))
        #expect(keeper.begins(episode(3), at: after(minutes: 110)))
        #expect(keeper.isDue(at: after(minutes: 165)))
        #expect(keeper.words(at: after(minutes: 165)) == "2 episode(s) went on by themselves, 165 min since the last press")
    }

    @Test func whereTheSettingIsOffNothingIsEverDue() {
        var asks = false
        let keeper = SittingKeeper { asks }
        keeper.begins(episode(1), at: chosen)
        keeper.goesOnByItself(to: episode(2))
        keeper.begins(episode(2), at: after(minutes: 55))
        keeper.goesOnByItself(to: episode(3))
        keeper.begins(episode(3), at: after(minutes: 110))
        #expect(!keeper.isDue(at: after(minutes: 165)))
        // Turned on in the middle of an evening, it holds from there.
        asks = true
        #expect(keeper.isDue(at: after(minutes: 165)))
    }

    @Test func aPlaySomebodyChoseBeginsASittingOfItsOwn() {
        let keeper = SittingKeeper { true }
        keeper.begins(episode(1), at: chosen)
        keeper.goesOnByItself(to: episode(2))
        keeper.begins(episode(2), at: after(minutes: 55))
        keeper.goesOnByItself(to: episode(3))
        // Not the episode that was to follow: somebody chose this.
        #expect(!keeper.begins(.film(titleID: "tt2395427"), at: after(minutes: 110)))
        #expect(!keeper.isDue(at: after(minutes: 300)))
    }

    @Test func aPressBeginsTheCountAgainAndTheSameEpisodeOpenedAfterItIsNoLongSitting() {
        let keeper = SittingKeeper { true }
        keeper.begins(episode(1), at: chosen)
        keeper.goesOnByItself(to: episode(2))
        keeper.begins(episode(2), at: after(minutes: 55))
        keeper.goesOnByItself(to: episode(3))
        keeper.begins(episode(3), at: after(minutes: 110))
        // Menu out of the player, and Play on the same episode again.
        keeper.pressed(at: after(minutes: 120))
        #expect(keeper.begins(episode(3), at: after(minutes: 121)))
        #expect(!keeper.isDue(at: after(minutes: 400)))
        #expect(keeper.words(at: after(minutes: 130)) == "0 episode(s) went on by themselves, 10 min since the last press")
    }

    @Test func aRuleFromTheLaunchArgumentsAsksAtTheFirstEnd() {
        let keeper = SittingKeeper(rule: Sitting.Rule(episodes: 1, seconds: 0)) { true }
        keeper.begins(episode(1), at: chosen)
        #expect(keeper.isDue(at: after(minutes: 1)))
    }
}
