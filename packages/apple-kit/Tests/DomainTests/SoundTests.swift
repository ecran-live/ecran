import Domain
import Testing

/// The sound's level, under a slider and a key.
@Suite struct SoundTests {
    @Test func aLevelIsHeldBetweenSilenceAndAsLoudAsItGoes() {
        #expect(Sound(level: -1).level == 0 && Sound(level: 3).level == 1 && Sound(level: .nan).level == 1)
    }

    @Test func aKeysPressesAreWholeSteps() {
        var sound = Sound.standard
        for _ in 0..<10 { sound = sound.moved(by: -1) }
        #expect(sound.percent == 50)
        // From a level a slider left between two steps, a press goes to a step.
        #expect(Sound(level: 0.52).moved(by: 1).percent == 55)
        #expect(Sound(level: 0.02).moved(by: -1).level == 0 && Sound(level: 0.99).moved(by: 1).level == 1)
    }

    @Test func aSilenceKeepsTheLevelAndALevelThatIsSetEndsIt() {
        let silent = Sound(level: 0.6).toggled
        #expect(silent.isMuted && silent.level == 0.6 && silent.heard == 0)
        #expect(silent.toggled == Sound(level: 0.6))
        #expect(silent.moved(by: 1) == Sound(level: 0.65) && silent.at(0.2) == Sound(level: 0.2))
    }
}
