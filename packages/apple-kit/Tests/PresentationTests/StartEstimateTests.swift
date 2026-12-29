import Foundation
@testable import Presentation
import Testing

@Suite struct StartEstimateTests {
    /// A gate of 20 s filling at `rate` seconds of video a second.
    private func filled(at rate: Double, for seconds: Int, from start: Double = 0) -> StartEstimate {
        var estimate = StartEstimate()
        for second in 0...seconds {
            estimate.sampled(ahead: start + rate * Double(second), at: Double(second), gate: 20)
        }
        return estimate
    }

    @Test func nothingIsGuessedBeforeThereIsARateToGoBy() {
        #expect(filled(at: 0.5, for: 4).seconds == nil)
        #expect(filled(at: 0.5, for: 5).seconds != nil)
        // Samples that know no seconds ahead are no rate either.
        var estimate = StartEstimate()
        for second in 0...20 { estimate.sampled(ahead: nil, at: Double(second), gate: 20) }
        #expect(estimate.seconds == nil && estimate.words == nil)
    }

    @Test func whatIsMissingAtTheRateItArrivesIsTheGuess() throws {
        // Half a second of video a second, 5 s there after 10: 15 to come, 30 s.
        let estimate = filled(at: 0.5, for: 10)
        #expect(abs(try #require(estimate.seconds) - 30) < 0.001)
        #expect(estimate.words == "about 30 seconds")
    }

    @Test func theRateIsTheLastSecondsNotTheWholeWait() throws {
        // Eight seconds of nothing, then a link that delivers.
        var estimate = StartEstimate()
        for second in 0...8 { estimate.sampled(ahead: 0, at: Double(second), gate: 20) }
        #expect(estimate.seconds == nil)
        for second in 9...17 { estimate.sampled(ahead: Double(second - 8), at: Double(second), gate: 20) }
        // 9 s ahead, a second of video a second over the last eight: 11 to go.
        #expect(abs(try #require(estimate.seconds) - 11) < 0.001)
    }

    @Test func whereNothingArrivesNothingIsSaid() {
        var estimate = filled(at: 0.5, for: 10)
        for second in 11...19 { estimate.sampled(ahead: 5, at: Double(second), gate: 20) }
        #expect(estimate.seconds == nil)
    }

    @Test func aGuessDoesNotCreepUpButAWrongOneIsLeft() throws {
        var estimate = filled(at: 0.5, for: 10)          // 30 s
        // A little slower for a moment: the guess stays where it was.
        estimate.sampled(ahead: 5.2, at: 11, gate: 20)
        #expect(abs(try #require(estimate.seconds) - 30) < 0.001)
        // Much slower for long: it was wrong, and is said anew.
        for second in 12...19 { estimate.sampled(ahead: 5.2 + 0.1 * Double(second - 11), at: Double(second), gate: 20) }
        #expect(try #require(estimate.seconds) > 60)
    }

    @Test(arguments: [
        (2.0, nil), (6.4, "about 6 seconds"), (9.4, "about 9 seconds"), (14, "about 15 seconds"), (22, "about 20 seconds"),
        (50, "about 50 seconds"), (55, "about a minute"), (89, "about a minute"), (100, "about 2 minutes"),
        (170, "about 3 minutes"), (700, nil),
    ] as [(Double, String?)])
    func aGuessIsSaidRoundlyOrNotAtAll(seconds: Double, words: String?) {
        #expect(StartEstimate.words(seconds) == words)
    }
}
