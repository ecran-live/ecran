import Presentation
import Testing

@Suite struct JumpMarkTests {
    @Test func itSaysAJumpAsItsSignAndItsSeconds() {
        #expect(JumpMark(from: 100, asked: 10, duration: 1500).text == "+10 s")
        #expect(JumpMark(from: 100, asked: -10, duration: 1500).text == "−10 s")
        #expect(JumpMark(from: 100, asked: 50, duration: 1500).text == "+50 s")
        #expect(JumpMark(from: 100, asked: 10, duration: 1500).isForward)
        #expect(!JumpMark(from: 100, asked: -10, duration: 1500).isForward)
    }

    @Test func fromAMinuteOnItSaysMinutes() {
        #expect(JumpMark(from: 100, asked: 60, duration: 1500).text == "+1 min")
        #expect(JumpMark(from: 100, asked: 90, duration: 1500).text == "+1 min 30 s")
        #expect(JumpMark(from: 900, asked: -600, duration: 1500).text == "−10 min")
    }

    @Test func aFilesEndsStopAJumpShort() {
        #expect(JumpMark(from: 4.3, asked: -10, duration: 1500).text == "−4 s")
        #expect(JumpMark(from: 1494, asked: 10, duration: 1500).text == "+6 s")
        // A length that is not known yet stops nothing.
        #expect(JumpMark(from: 1494, asked: 10, duration: 0).text == "+10 s")
        // Nowhere to go: nothing to say.
        #expect(JumpMark(from: 0, asked: -10, duration: 1500).text == nil)
        #expect(JumpMark(from: 0.2, asked: -10, duration: 1500).text == nil)
    }

    @Test func pressesTheSameWayAddAndAPressTheOtherWayBeginsAgain() {
        let once = JumpMark(from: 100, asked: 10, duration: 1500)
        let twice = once.pressed(10, at: 110, duration: 1500)
        #expect(twice == JumpMark(from: 100, asked: 20, duration: 1500) && twice.text == "+20 s")
        let back = twice.pressed(-10, at: 120, duration: 1500)
        #expect(back == JumpMark(from: 120, asked: -10, duration: 1500) && back.text == "−10 s")
        // Three back from 0:25: the beginning is 25 s away, not 30.
        let far = JumpMark(from: 25, asked: -10, duration: 1500).pressed(-10, at: 15, duration: 1500).pressed(-10, at: 5, duration: 1500)
        #expect(far.text == "−25 s")
    }
}
