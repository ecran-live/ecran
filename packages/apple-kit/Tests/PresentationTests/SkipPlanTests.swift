import Domain
@testable import Presentation
import Testing

@Suite struct SkipPlanTests {
    private let netflix = [Chapter(start: 0, name: "Recap"), Chapter(start: 40, name: "Intro"),
                           Chapter(start: 130, name: "Part 01"), Chapter(start: 1326, name: "Credits")]
    private let bySound = SkipTimes(intro: .init(start: 118.5, end: 162, by: .sound), settled: true)
    private let byCrowd = SkipTimes(intro: .init(start: 124, end: 170, by: .crowd), recap: .init(start: 0, end: 20, by: .crowd), settled: false)

    @Test func theFilesOwnChaptersComeFirstWhateverTheServerSays() {
        var plan = SkipPlan()
        plan.marked(netflix)
        #expect(plan.intro == Skippable(kind: .intro, start: 40, end: 130, origin: .chapters))
        #expect(plan.recap == Skippable(kind: .recap, start: 0, end: 40, origin: .chapters))
        #expect(plan.told(bySound, shown: nil).isEmpty)
        #expect(plan.told(byCrowd, shown: nil).isEmpty)
        #expect(plan.intro?.origin == .chapters && plan.recap?.origin == .chapters)
        // And they take the place of what the server said before them.
        var late = SkipPlan()
        _ = late.told(bySound, shown: nil)
        late.marked(netflix)
        #expect(late.intro?.origin == .chapters)
        #expect(!plan.introCouldBeSurer)
    }

    @Test func aSurerWordTakesTheCrowdsPlaceAndNeverTheOtherWay() {
        var plan = SkipPlan()
        #expect(plan.introCouldBeSurer)
        #expect(plan.told(byCrowd, shown: nil).map(\.kind) == [.intro, .recap])
        #expect(plan.intro == Skippable(kind: .intro, start: 124, end: 170, origin: .crowd))
        #expect(plan.introCouldBeSurer)
        #expect(plan.told(bySound, shown: nil) == [Skippable(kind: .intro, start: 118.5, end: 162, origin: .sound)])
        #expect(!plan.introCouldBeSurer)
        // The crowd's word again changes nothing, and what it said of the recap stays.
        #expect(plan.told(byCrowd, shown: nil).isEmpty)
        #expect(plan.intro?.origin == .sound && plan.recap?.origin == .crowd)
        // The server found the intro longer once it had more episodes.
        let longer = SkipTimes(intro: .init(start: 118.5, end: 171, by: .sound))
        #expect(plan.told(longer, shown: nil).map(\.end) == [171])
        // And the same times with more episodes that agree are news too.
        let agreed = SkipTimes(intro: .init(start: 118.5, end: 171, by: .sound, agreed: 3))
        #expect(plan.told(agreed, shown: nil).map(\.agreed) == [3])
        // An answer that names nothing takes nothing away.
        #expect(plan.told(SkipTimes(), shown: nil).isEmpty)
        #expect(plan.intro?.end == 171)
    }

    @Test func aPartWhoseOfferIsOnTheScreenStaysAsItIs() {
        var plan = SkipPlan()
        _ = plan.told(byCrowd, shown: nil)
        #expect(plan.told(bySound, shown: .intro).isEmpty)
        #expect(plan.intro?.origin == .crowd)
        // The other part is not on the screen.
        let recap = SkipTimes(recap: .init(start: 0, end: 31, by: .crowd))
        #expect(plan.told(recap, shown: .intro).map(\.kind) == [.recap])
        // Once the offer is gone the surer word is taken.
        #expect(plan.told(bySound, shown: nil).map(\.origin) == [.sound])
    }

    @Test func whatIsNotWorthAButtonOrTooLongForOneIsNotThere() {
        var plan = SkipPlan()
        let odd = SkipTimes(intro: .init(start: 10, end: 13, by: .sound), recap: .init(start: 0, end: 400, by: .crowd))
        #expect(plan.told(odd, shown: nil).isEmpty)
        #expect(plan.intro == nil && plan.recap == nil)
    }

    @Test func theOfferIsThePartThePlayIsInUntilJustBeforeItsEnd() {
        var plan = SkipPlan()
        _ = plan.told(SkipTimes(intro: .init(start: 80, end: 125, by: .sound), recap: .init(start: 0, end: 47, by: .crowd)), shown: nil)
        #expect(plan.offered(at: 0)?.kind == .recap)
        #expect(plan.offered(at: 44.9)?.kind == .recap)
        #expect(plan.offered(at: 45) == nil)
        #expect(plan.offered(at: 79.9) == nil)
        #expect(plan.offered(at: 80)?.kind == .intro)
        #expect(plan.offered(at: 123) == nil)
        // A recap that runs into the intro: the intro has the corner there.
        var joined = SkipPlan()
        _ = joined.told(SkipTimes(intro: .init(start: 30, end: 90, by: .sound), recap: .init(start: 0, end: 40, by: .crowd)), shown: nil)
        #expect(joined.offered(at: 29)?.kind == .recap && joined.offered(at: 31)?.kind == .intro)
    }

    @Test func aRecapIsAChapterNamedSoWhole() {
        for name in ["Recap", "RECAP", "Previously", "Previously on", "Last time", "The Story So Far"] {
            let chapters = [Chapter(start: 0, name: name), Chapter(start: 31, name: "Intro"), Chapter(start: 120, name: "Part 01")]
            #expect(RecapSkip.recap(in: chapters) == Skippable(kind: .recap, start: 0, end: 31, origin: .chapters), "\(name)")
        }
        // Not a part of a name, not without an end, not three seconds.
        #expect(RecapSkip.recap(in: [Chapter(start: 0, name: "Previously on Lost"), Chapter(start: 60, name: "Part 01")]) == nil)
        #expect(RecapSkip.recap(in: [Chapter(start: 0, name: "Intro and Recap"), Chapter(start: 60, name: "Part 01")]) == nil)
        #expect(RecapSkip.recap(in: [Chapter(start: 0, name: "Part 01"), Chapter(start: 60, name: "Recap")]) == nil)
        #expect(RecapSkip.recap(in: [Chapter(start: 0, name: "Recap"), Chapter(start: 3, name: "Part 01")]) == nil)
        #expect(RecapSkip.recap(in: []) == nil)
    }
}
