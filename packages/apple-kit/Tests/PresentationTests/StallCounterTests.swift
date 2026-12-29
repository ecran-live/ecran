import Foundation
@testable import Presentation
import Testing

/// What counts as a stall, exclusion by exclusion. Time is the tests' own.
@Suite struct StallCounterTests {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)
    private func t(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

    /// A counter whose playback runs from 0 to `until`, a frame every 40 ms.
    private func playing(until: Double = 10) -> StallCounter {
        var counter = StallCounter()
        counter.firstFrame()
        advance(&counter, from: 0, to: until)
        return counter
    }

    @discardableResult
    private func advance(_ counter: inout StallCounter, from: Double, to: Double, offset: Double = 0) -> [StallCounter.Event] {
        var events: [StallCounter.Event] = []
        var p = from
        while p <= to + 0.0001 {
            events += counter.positionChanged(p, at: t(p + offset))
            p += 0.04
        }
        return events
    }

    /// Pulses every 100 ms over a stretch of time with the position still.
    private func pulses(_ counter: inout StallCounter, from: Double, to: Double, readBlocked: Bool = false) -> [StallCounter.Event] {
        var events: [StallCounter.Event] = []
        var at = from
        while at <= to + 0.0001 {
            events += counter.pulse(readBlocked: readBlocked, at: t(at))
            at += 0.1
        }
        return events
    }

    /// One wait ended, of this kind and length (to the frame: 40 ms).
    private func expectEnded(_ events: [StallCounter.Event], _ kind: StallCounter.Kind, seconds: Double, why: String,
                             dataWait: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
        guard events.count == 1, case .ended(let gotKind, let gotSeconds, let gotWhy, let gotDataWait) = events[0] else {
            Issue.record("expected one wait to end, got \(events)", sourceLocation: sourceLocation)
            return
        }
        #expect(gotKind == kind && gotWhy == why && gotDataWait == dataWait, sourceLocation: sourceLocation)
        #expect(abs(gotSeconds - seconds) < 0.05, "\(gotSeconds) s", sourceLocation: sourceLocation)
    }

    @Test func playbackBeginsWhenThePositionFirstAdvancesAfterTheFirstFrame() {
        var counter = StallCounter()
        #expect(counter.positionChanged(0, at: t(0)).isEmpty)
        #expect(counter.positionChanged(0.04, at: t(0.04)).isEmpty) // no frame shown yet
        counter.firstFrame()
        #expect(counter.positionChanged(0.08, at: t(0.08)) == [.playbackBegan])
        #expect(counter.playbackStarted)
    }

    @Test func nothingIsCountedWhileTheGateHoldsTheFirstFrame() {
        var counter = StallCounter()
        counter.firstFrame()
        _ = counter.positionChanged(0, at: t(0))
        #expect(pulses(&counter, from: 0, to: 30).isEmpty)
        #expect(counter.stalls == 0)
    }

    @Test func aFreezeUnderHalfASecondIsNotAStall() {
        var counter = playing(until: 10)
        #expect(pulses(&counter, from: 10.1, to: 10.4, readBlocked: true).isEmpty)
        advance(&counter, from: 10.04, to: 11, offset: 0.45)
        #expect(counter.stalls == 0)
    }

    @Test func aFrozenPositionIsAStallFromItsLastAdvanceUntilItMoves() {
        var counter = playing(until: 10)
        counter.starvedChanged(true)
        let began = pulses(&counter, from: 10.1, to: 13)
        #expect(began == [.began(.stall, number: 1, dataWait: true)])
        #expect(counter.frozen == .stall)
        counter.starvedChanged(false)
        let ended = counter.positionChanged(10.04, at: t(13.2))
        expectEnded(ended, .stall, seconds: 3.2, why: "position advanced", dataWait: true)
        #expect(counter.stalls == 1)
        #expect(abs(counter.stallSeconds - 3.2) < 0.05)
        #expect(counter.stallsNotData == 0)
        #expect(counter.frozen == nil)
    }

    @Test func aBlockedReadDuringTheFreezeIsItsCause() {
        var counter = playing(until: 10)
        #expect(pulses(&counter, from: 10.1, to: 10.6) == [.began(.stall, number: 1, dataWait: false)])
        _ = counter.pulse(readBlocked: true, at: t(10.7))
        expectEnded(counter.positionChanged(10.04, at: t(11)), .stall, seconds: 1, why: "position advanced", dataWait: true)
        #expect(counter.stallsNotData == 0)
    }

    @Test func aStallWithNoDataWaitIsStillAStallAndTaggedSo() {
        var counter = playing(until: 10)
        _ = pulses(&counter, from: 10.1, to: 12)
        let ended = counter.positionChanged(10.04, at: t(12))
        expectEnded(ended, .stall, seconds: 2, why: "position advanced", dataWait: false)
        #expect(counter.stalls == 1 && counter.stallsNotData == 1)
    }

    @Test func aPauseByTheUserIsNotAStall() {
        var counter = playing(until: 10)
        #expect(counter.userPauseChanged(true, at: t(10.1)).isEmpty)
        #expect(pulses(&counter, from: 10.2, to: 60).isEmpty)
        #expect(counter.userPauseChanged(false, at: t(60)).isEmpty)
        // The 500 ms run from the resume, not from before the pause.
        #expect(pulses(&counter, from: 60.1, to: 60.4).isEmpty)
        advance(&counter, from: 10.04, to: 11, offset: 50.3)
        #expect(counter.stalls == 0)
    }

    @Test func aPauseClosesAStallThatWasUnderWay() {
        var counter = playing(until: 10)
        _ = pulses(&counter, from: 10.1, to: 12, readBlocked: true)
        expectEnded(counter.userPauseChanged(true, at: t(12)), .stall, seconds: 2, why: "user paused", dataWait: true)
        #expect(counter.stalls == 1)
    }

    @Test func aWaitRightAfterASeekIsASeekWaitUntilOneSecondHasPlayed() {
        var counter = playing(until: 10)
        counter.seekBegan()
        // The jump itself is not an advance, before or after the frame.
        #expect(counter.positionChanged(70, at: t(10.1)).isEmpty)
        counter.seekLanded()
        // mpv ticks the position once at the target, then pauses to refill.
        _ = counter.positionChanged(70.04, at: t(10.2))
        #expect(pulses(&counter, from: 10.3, to: 14, readBlocked: true) == [.began(.seekWait, number: 1, dataWait: true)])
        expectEnded(counter.positionChanged(70.08, at: t(14)), .seekWait, seconds: 3.8, why: "position advanced", dataWait: true)
        #expect(counter.stalls == 0 && counter.seekWaits == 1)
        // One second of playback past the seek, and a wait is a stall again.
        advance(&counter, from: 70.12, to: 71.2, offset: -56.08)
        #expect(pulses(&counter, from: 15.2, to: 16, readBlocked: true) == [.began(.stall, number: 1, dataWait: true)])
    }

    @Test func aWaitRightAfterATrackWasSwitchedIsATrackWaitUntilOneSecondHasPlayed() {
        var counter = playing(until: 10)
        counter.trackSwitched()
        // mpv plays on for a few frames, then reads the file again.
        advance(&counter, from: 10.04, to: 10.2)
        #expect(pulses(&counter, from: 10.3, to: 11, readBlocked: true) == [.began(.trackWait, number: 1, dataWait: true)])
        expectEnded(counter.positionChanged(10.24, at: t(11)), .trackWait, seconds: 0.8, why: "position advanced", dataWait: true)
        #expect(counter.stalls == 0 && counter.trackWaits == 1)
        #expect(abs(counter.trackWaitSeconds - 0.8) < 0.05)
        // One second of playback past the switch, and a wait is a stall again.
        advance(&counter, from: 10.28, to: 11.4, offset: 0.76)
        #expect(pulses(&counter, from: 12.3, to: 13, readBlocked: true) == [.began(.stall, number: 1, dataWait: true)])
    }

    @Test func aStallUnderWayWhenATrackIsSwitchedStaysAStall() {
        var counter = playing(until: 10)
        #expect(pulses(&counter, from: 10.1, to: 11, readBlocked: true) == [.began(.stall, number: 1, dataWait: true)])
        counter.trackSwitched()
        expectEnded(counter.positionChanged(10.04, at: t(12)), .stall, seconds: 2, why: "position advanced", dataWait: true)
        #expect(counter.stalls == 1 && counter.trackWaits == 0)
    }

    @Test func aTrackGivenBeforeThePictureMovesStartsNoTrackWait() {
        var counter = StallCounter()
        counter.firstFrame()
        counter.trackSwitched() // a kept choice, on the file's load
        advance(&counter, from: 0, to: 0.5)
        #expect(pulses(&counter, from: 0.6, to: 2, readBlocked: true) == [.began(.stall, number: 1, dataWait: true)])
    }

    @Test func aWaitWhileTheAppIsAwayIsABackgroundWait() {
        var counter = playing(until: 10)
        #expect(counter.appActiveChanged(false, at: t(10)).isEmpty)
        #expect(pulses(&counter, from: 10.1, to: 20, readBlocked: true) == [.began(.backgroundWait, number: 1, dataWait: true)])
        #expect(counter.appActiveChanged(true, at: t(20)).isEmpty)
        #expect(counter.stalls == 0 && counter.backgroundWaits == 1)
    }

    @Test func backInTheForegroundAWaitForDataBecomesAStall() {
        var counter = playing(until: 10)
        _ = counter.appActiveChanged(false, at: t(10))
        _ = pulses(&counter, from: 10.1, to: 20, readBlocked: true)
        _ = counter.appActiveChanged(true, at: t(20))
        // Still waiting for data once active: the background wait ends…
        let back = counter.pulse(readBlocked: true, at: t(20.1))
        expectEnded(back, .backgroundWait, seconds: 10.1, why: "the app is active again and the play is waiting for data", dataWait: true)
        // …and what follows is counted from that moment.
        #expect(pulses(&counter, from: 20.2, to: 21, readBlocked: true) == [.began(.stall, number: 1, dataWait: true)])
        expectEnded(counter.positionChanged(10.04, at: t(52.1)), .stall, seconds: 32, why: "position advanced", dataWait: true)
    }

    @Test func thePictureComingBackIsStillTheBackgrounds() {
        var counter = playing(until: 10)
        _ = counter.appActiveChanged(false, at: t(10))
        _ = pulses(&counter, from: 10.1, to: 20)
        _ = counter.appActiveChanged(true, at: t(20))
        // Active again, frozen, but nothing waits for data: 2.6 s on the device.
        #expect(pulses(&counter, from: 20.1, to: 22.6).isEmpty)
        expectEnded(counter.positionChanged(10.04, at: t(22.6)), .backgroundWait, seconds: 12.6, why: "position advanced", dataWait: false)
        #expect(counter.stalls == 0)
    }

    @Test func aStallUnderWayWhenTheAppLeavesIsClosedThereAndStaysCounted() {
        var counter = playing(until: 10)
        _ = pulses(&counter, from: 10.1, to: 13, readBlocked: true)
        expectEnded(counter.appActiveChanged(false, at: t(13)), .stall, seconds: 3, why: "the app left the foreground", dataWait: true)
        #expect(pulses(&counter, from: 13.1, to: 14, readBlocked: true) == [.began(.backgroundWait, number: 1, dataWait: true)])
        #expect(counter.stalls == 1)
    }

    @Test func theLastFrameOfTheFileIsNotAStall() {
        var counter = playing(until: 100)
        #expect(pulses(&counter, from: 100.1, to: 100.7) == [.began(.stall, number: 1, dataWait: false)])
        #expect(counter.endOfFileChanged(true, duration: 100.5, at: t(100.8)) == [.retracted, .endOfFile])
        #expect(counter.stalls == 0)
        #expect(pulses(&counter, from: 100.9, to: 200).isEmpty)
    }

    @Test func anEndShortOfTheFileIsThePlayerGivingUp() {
        var counter = playing(until: 100)
        let events = counter.endOfFileChanged(true, duration: 1682, at: t(100.1))
        #expect(events.count == 1)
        guard case .endedEarly(let position, let duration)? = events.first else {
            Issue.record("expected the early end, got \(events)")
            return
        }
        #expect(abs(position - 100) < 0.05 && duration == 1682)
    }

    @Test func closingThePlayCountsAStallUnderWay() {
        var counter = playing(until: 10)
        _ = pulses(&counter, from: 10.1, to: 12, readBlocked: true)
        expectEnded(counter.finish(at: t(12)), .stall, seconds: 2, why: "the play was closed", dataWait: true)
        #expect(pulses(&counter, from: 12.1, to: 20).isEmpty)
        #expect(counter.finish(at: t(20)).isEmpty)
    }
}
