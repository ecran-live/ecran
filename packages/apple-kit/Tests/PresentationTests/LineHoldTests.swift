import Presentation
import Testing

@Suite struct LineHoldTests {
    private func near(_ value: Double, _ wanted: Double, within tolerance: Double = 0.5) -> Bool {
        abs(value - wanted) <= tolerance
    }

    @Test func theKnobRunsFasterAndFasterTheLongerTheArrowIsHeld() {
        // Two presses' worth a second at first, twice as fast after every second and a half,
        #expect(LineHold.speed(after: 0) == 20)
        #expect(near(LineHold.speed(after: 1.5), 40))
        #expect(near(LineHold.speed(after: 3), 80))
        #expect(near(LineHold.speed(after: 6), 320))
        // and no faster than ten minutes a second.
        #expect(LineHold.speed(after: 8) == 600)
        #expect(LineHold.speed(after: 60) == 600)
    }

    @Test func itGathersSpeedAllTheWhileAndNotInSteps() {
        // Every half second of a hold goes further than the half second before it.
        var before = 0.0
        var stride = 0.0
        for half in 1...14 {
            let far = LineHold.distance(after: Double(half) / 2)
            #expect(far - before > stride, "the half second up to \(Double(half) / 2) s")
            stride = far - before
            before = far
        }
    }

    @Test func howFarAHoldGoes() {
        #expect(LineHold.distance(after: 0) == 0)
        #expect(near(LineHold.distance(after: 1), 25.4))
        #expect(near(LineHold.distance(after: 2), 65.8))
        #expect(near(LineHold.distance(after: 3), 129.8))
        #expect(near(LineHold.distance(after: 4), 231.5))
        #expect(near(LineHold.distance(after: 6), 649.2))
        // An episode's length in under eight seconds, a film's in about seventeen.
        #expect(LineHold.distance(after: 8) > 1320)
        #expect(LineHold.distance(after: 17.5) > 7200)
        // At full speed every second more is ten minutes more.
        #expect(near(LineHold.distance(after: 12) - LineHold.distance(after: 11), 600))
    }

    @Test func itRunsTheWayThatIsHeld() {
        let far = LineHold.distance(after: 3)
        #expect(LineHold(from: 600, isForward: true, duration: 1500).target(after: 3) == 600 + far)
        #expect(LineHold(from: 600, isForward: false, duration: 1500).target(after: 3) == 600 - far)
    }

    @Test func itStopsAtTheFilesBeginningAndALittleBeforeItsEnd() {
        #expect(LineHold(from: 100, isForward: false, duration: 1500).target(after: 6) == 0)
        // An episode from its beginning: at its end in under eight seconds, and not past it.
        #expect(LineHold(from: 0, isForward: true, duration: 1320).target(after: 6) < 1310)
        #expect(LineHold(from: 0, isForward: true, duration: 1320).target(after: 8) == 1310)
        #expect(LineHold(from: 0, isForward: true, duration: 1320).target(after: 60) == 1310)
    }

    @Test func aHoldForwardThatBeginsInTheLastSecondsGoesNowhere() {
        #expect(LineHold(from: 1316, isForward: true, duration: 1320).target(after: 5) == 1316)
        // Back from there it runs like any other.
        #expect(near(LineHold(from: 1316, isForward: false, duration: 1320).target(after: 1), 1290.6))
    }
}
