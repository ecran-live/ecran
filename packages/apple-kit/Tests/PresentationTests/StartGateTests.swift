import Domain
@testable import Presentation
import Testing

@Suite struct StartGateTests {
    @Test func itWaitsForTwentySecondsAhead() {
        var gate = StartGate()
        #expect(gate.check(EngineSample(ahead: 19.9, durationKnown: true), firstFrameShown: true) == .wait)
        #expect(!gate.isOpen)
        #expect(gate.check(EngineSample(ahead: 20.7, durationKnown: true), firstFrameShown: true) == .open("20.7 s ahead"))
        #expect(gate.isOpen)
    }

    /// A film on an Apple TV once had its first picture at 6.2 s and
    /// played at 8.1 s, on a link that gave nine times what the film
    /// plays.
    @Test func onAFastLinkAFewSecondsAheadAreEnough() {
        var gate = StartGate()
        let sample = EngineSample(ahead: 11, arriving: 9.2, durationKnown: true)
        #expect(gate.check(sample, firstFrameShown: true) == .open("11.0 s ahead, and the film arrives 9 times as fast as it plays"))
        #expect(gate.isOpen)
    }

    @Test func aFastLinkDoesNotOpenItBeforeTheFirstPicture() {
        var gate = StartGate()
        #expect(gate.check(EngineSample(ahead: 11, arriving: 9.2, durationKnown: true), firstFrameShown: false) == .wait)
    }

    @Test func aFastLinkStillWaitsForItsFewSeconds() {
        var gate = StartGate()
        #expect(gate.check(EngineSample(ahead: 4.9, arriving: 30, durationKnown: true), firstFrameShown: true) == .wait)
        #expect(gate.check(EngineSample(ahead: 5, arriving: 30, durationKnown: true), firstFrameShown: true)
            == .open("5.0 s ahead, and the film arrives 30 times as fast as it plays"))
    }

    /// A slow link, a file the server waits on its sources for, a rate
    /// nobody knows: the twenty seconds stay the rule.
    @Test func onASlowLinkItWaitsForTwentySeconds() {
        var gate = StartGate()
        #expect(gate.check(EngineSample(ahead: 15, arriving: 3.9, durationKnown: true), firstFrameShown: true) == .wait)
        #expect(gate.check(EngineSample(ahead: 15, arriving: 0, durationKnown: true), firstFrameShown: true) == .wait)
        #expect(gate.check(EngineSample(ahead: 15, arriving: nil, durationKnown: true), firstFrameShown: true) == .wait)
        #expect(gate.check(EngineSample(ahead: 20, arriving: 1.5, durationKnown: true), firstFrameShown: true) == .open("20.0 s ahead"))
    }

    @Test func aWholeFileOpensItSooner() {
        var gate = StartGate()
        #expect(gate.check(EngineSample(ahead: 12, complete: true, durationKnown: true), firstFrameShown: false)
            == .open("the whole file is local"))
    }

    @Test func withoutADurationThereIsNothingToWaitFor() {
        var gate = StartGate()
        let sample = EngineSample(ahead: nil, durationKnown: false)
        #expect(gate.check(sample, firstFrameShown: false) == .wait) // not before the first frame
        #expect(gate.check(sample, firstFrameShown: true) == .wait)
        #expect(gate.check(sample, firstFrameShown: true) == .wait)
        #expect(gate.check(sample, firstFrameShown: true) == .open("no duration, so no gate"))
    }

}
