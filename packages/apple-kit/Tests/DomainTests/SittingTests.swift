@testable import Domain
import Foundation
import Testing

/// Three episodes and ninety minutes with nobody at the remote, both,
/// before the screen asks.
@Suite struct SittingTests {
    private let chosen = Date(timeIntervalSince1970: 1_000_000)

    private func after(minutes: Double) -> Date { chosen.addingTimeInterval(minutes * 60) }

    @Test func anHourLongSeriesIsAskedAboutAtTheEndOfItsThirdEpisode() {
        var sitting = Sitting(from: chosen)
        #expect(!sitting.asks(atTheEndOfOneMore: after(minutes: 45)))
        sitting.anEpisodeEndedByItself()
        // Ninety minutes, and only the second episode.
        #expect(!sitting.asks(atTheEndOfOneMore: after(minutes: 90)))
        sitting.anEpisodeEndedByItself()
        #expect(sitting.asks(atTheEndOfOneMore: after(minutes: 135)))
    }

    @Test func aHalfHourComedyIsAskedAboutAtTheEndOfItsFifth() {
        var sitting = Sitting(from: chosen)
        for episode in 1...4 {
            #expect(!sitting.asks(atTheEndOfOneMore: after(minutes: Double(episode) * 22)), "after episode \(episode)")
            sitting.anEpisodeEndedByItself()
        }
        #expect(sitting.asks(atTheEndOfOneMore: after(minutes: 110)))
    }

    @Test func aPressBeginsTheCountAgain() {
        var sitting = Sitting(from: chosen)
        sitting.anEpisodeEndedByItself()
        sitting.anEpisodeEndedByItself()
        sitting.pressed(at: after(minutes: 100))
        #expect(sitting.endedUntouched == 0 && sitting.untouchedSince == after(minutes: 100))
        #expect(!sitting.asks(atTheEndOfOneMore: after(minutes: 135)))
        sitting.anEpisodeEndedByItself()
        sitting.anEpisodeEndedByItself()
        // Three since the press, and under ninety minutes since it.
        #expect(!sitting.asks(atTheEndOfOneMore: after(minutes: 189)))
        #expect(sitting.asks(atTheEndOfOneMore: after(minutes: 190)))
        #expect(sitting.minutesUntouched(at: after(minutes: 190)) == 90)
    }

    @Test func aRuleOfItsOwnForARunFromTheLaptop() {
        let sitting = Sitting(from: chosen)
        #expect(sitting.asks(atTheEndOfOneMore: after(minutes: 1), by: Sitting.Rule(episodes: 1, seconds: 0)))
        // No rule asks before an episode has ended.
        #expect(Sitting.Rule(episodes: 0, seconds: -5) == Sitting.Rule(episodes: 1, seconds: 0))
    }
}
