import Domain
@testable import Presentation
import Testing

@Suite struct IntroSkipTests {
    /// The chapters of a Netflix file, as its releases have them.
    private let netflix = [Chapter(start: 0, name: "Part 01"), Chapter(start: 102.5, name: "Intro"),
                           Chapter(start: 190.25, name: "Part 02"), Chapter(start: 1326.45, name: "Credits")]

    @Test func theIntroIsTheChapterTheFileCallsSoUntilTheNextOne() {
        #expect(IntroSkip.intro(in: netflix) == Intro(start: 102.5, end: 190.25))
        // In whatever order the engine lists them.
        #expect(IntroSkip.intro(in: netflix.reversed()) == Intro(start: 102.5, end: 190.25))
        for name in ["INTRO", " intro ", "Opening", "OP", "Opening Credits", "Main Titles", "Title Sequence", "Opening-Titles"] {
            let chapters = [Chapter(start: 0, name: "Cold open"), Chapter(start: 60, name: name), Chapter(start: 150, name: "Act 1")]
            #expect(IntroSkip.intro(in: chapters) == Intro(start: 60, end: 150), "\(name)")
        }
    }

    @Test func aFileThatNamesNoIntroHasNoneToSkip() {
        #expect(IntroSkip.intro(in: []) == nil)
        // A film's scenes, a disc's numbered chapters, chapters without names.
        #expect(IntroSkip.intro(in: [Chapter(start: 0, name: "Credits and Forward"), Chapter(start: 178, name: "Eye on the City")]) == nil)
        #expect(IntroSkip.intro(in: [Chapter(start: 0, name: "Chapter 01"), Chapter(start: 585, name: "Chapter 02")]) == nil)
        #expect(IntroSkip.intro(in: [Chapter(start: 0), Chapter(start: 124), Chapter(start: 868)]) == nil)
        // The name has to be the intro's, whole: no "close enough".
        #expect(IntroSkip.intro(in: [Chapter(start: 0, name: "Introduction to Chemistry"), Chapter(start: 90, name: "Lab")]) == nil)
        #expect(IntroSkip.intro(in: [Chapter(start: 0, name: "Intro and Recap"), Chapter(start: 90, name: "Part 1")]) == nil)
        #expect(IntroSkip.intro(in: [Chapter(start: 0, name: "Part 01"), Chapter(start: 3324, name: "Credits")]) == nil)
    }

    @Test func anIntroNeedsAnEndAndASensibleLength() {
        // The last chapter: nobody says where it ends.
        #expect(IntroSkip.intro(in: [Chapter(start: 0, name: "Part 01"), Chapter(start: 100, name: "Intro")]) == nil)
        // Three seconds are not worth a button; six minutes are not an intro.
        #expect(IntroSkip.intro(in: [Chapter(start: 10, name: "Intro"), Chapter(start: 13, name: "Part 01")]) == nil)
        #expect(IntroSkip.intro(in: [Chapter(start: 0, name: "Intro"), Chapter(start: 360, name: "Part 01")]) == nil)
        // The first that fits is taken.
        let two = [Chapter(start: 0, name: "Intro"), Chapter(start: 2, name: "Opening"), Chapter(start: 92, name: "Part 01")]
        #expect(IntroSkip.intro(in: two) == Intro(start: 2, end: 92))
    }

    @Test func theSkipIsOfferedFromItsStartUntilJustBeforeItsEnd() {
        let intro = Intro(start: 102.5, end: 190.25)
        #expect(!IntroSkip.offers(intro, at: 102))
        #expect(IntroSkip.offers(intro, at: 102.5))
        #expect(IntroSkip.offers(intro, at: 188))
        #expect(!IntroSkip.offers(intro, at: 188.5))
        #expect(!IntroSkip.offers(intro, at: 190.25))
    }
}
