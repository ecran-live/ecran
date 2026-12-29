import Domain
@testable import Presentation
import Testing

@Suite struct CreditsPlanTests {
    private let named = [Chapter(start: 0, name: "Part 01"), Chapter(start: 1400, name: "Credits")]
    private let cut = SkipTimes.Credits(start: 1275.4, by: .cut)

    @Test func theFilesOwnChaptersComeFirstWhateverTheServerSays() {
        var plan = CreditsPlan()
        plan.told(cut)
        #expect(plan.settle(chapters: named, duration: 1500, shown: false) == .took(CreditsMark(start: 1400, origin: .chapters)))
        #expect(plan.areNamed && plan.mark?.startsTheNextByItself == true)
        // Asked again, nothing changes.
        #expect(plan.settle(chapters: named, duration: 1500, shown: false) == nil)
        plan.told(SkipTimes.Credits(start: 1300, by: .black))
        #expect(plan.settle(chapters: named, duration: 1500, shown: false) == nil)
        #expect(plan.mark?.start == 1400)
    }

    @Test func whereTheFileNamesNoneTheServersWordIsTakenAndStartsNothingByItself() {
        var plan = CreditsPlan()
        #expect(plan.settle(chapters: [], duration: 1500, shown: false) == nil)
        plan.told(cut)
        let found = CreditsMark(start: 1275.4, origin: .picture(.cut))
        #expect(plan.settle(chapters: [], duration: 1500, shown: false) == .took(found))
        #expect(plan.mark == found && !plan.areNamed && !found.startsTheNextByItself)
        #expect(plan.settle(chapters: [], duration: 1500, shown: false) == nil)
        // An answer that names none leaves what it said before.
        plan.told(nil)
        #expect(plan.settle(chapters: [], duration: 1500, shown: false) == nil && plan.mark == found)
        #expect(found.words == "the server, by the picture (a cut to black before the last scene)")
        #expect(CreditsMark(start: 1, origin: .picture(.black)).words == "the server, by the picture (black to the end)")
    }

    @Test func chaptersListedLaterTakeTheServersPlace() {
        var plan = CreditsPlan()
        plan.told(cut)
        _ = plan.settle(chapters: [], duration: 1500, shown: false)
        // Even with the offer on the screen: the file's word is the file's.
        #expect(plan.settle(chapters: named, duration: 1500, shown: true) == .took(CreditsMark(start: 1400, origin: .chapters)))
    }

    @Test func theServersWordWaitsForTheFilesLengthAndForAnOfferToGo() {
        var plan = CreditsPlan()
        plan.told(cut)
        #expect(plan.settle(chapters: [], duration: 0, shown: false) == nil && plan.mark == nil)
        // The next episode's offer is on the screen: nothing is changed under it.
        #expect(plan.settle(chapters: [], duration: 1500, shown: true) == nil && plan.mark == nil)
        #expect(plan.settle(chapters: [], duration: 1500, shown: false) == .took(CreditsMark(start: 1275.4, origin: .picture(.cut))))
        // Nor is another word of the server's taken under an offer.
        plan.told(SkipTimes.Credits(start: 1300, by: .cut))
        #expect(plan.settle(chapters: [], duration: 1500, shown: true) == nil && plan.mark?.start == 1275.4)
        #expect(plan.settle(chapters: [], duration: 1500, shown: false) == .took(CreditsMark(start: 1300, origin: .picture(.cut))))
    }

    @Test func aPlaceThatCannotBeAFilesCreditsIsNotTaken() {
        // The file's first half; its very end.
        for start in [100.0, 749, 1496, 1600] {
            var plan = CreditsPlan()
            let told = SkipTimes.Credits(start: start, by: .black)
            plan.told(told)
            #expect(plan.settle(chapters: [], duration: 1500, shown: false) == .refused(told), "\(start)")
            // Said once, and not there.
            #expect(plan.settle(chapters: [], duration: 1500, shown: false) == nil && plan.mark == nil)
        }
        #expect(EndCredits.holds(750, in: 1500) && EndCredits.holds(1495, in: 1500))
        #expect(!EndCredits.holds(1400, in: 0))
    }

    @Test func aChapterThatWasTheCreditsOfAnotherLengthGivesWayToTheServer() {
        var plan = CreditsPlan()
        _ = plan.settle(chapters: named, duration: 1500, shown: false)
        plan.told(SkipTimes.Credits(start: 2900, by: .black))
        // The file is twice as long as first said: 1400 is in its first half.
        #expect(plan.settle(chapters: named, duration: 3000, shown: false) == .took(CreditsMark(start: 2900, origin: .picture(.black))))
    }
}
