import Domain
import Testing

/// A device with no TV set behind it: a play is told that nobody chose
/// to have a set follow, and nothing is asked of anybody.
@MainActor
@Suite struct NoDisplayTests {
    @Test func aPlayIsToldThatNothingWasChosenAndAsksNobody() async {
        let display = NoDisplay()
        #expect(display.standing.permission == .notChosen)
        #expect(await display.match(DisplayRequest(hertz: 24)) == .notChosen)
        display.release(anotherFollows: false)
        #expect(display.standing.permission == .notChosen)
    }
}
