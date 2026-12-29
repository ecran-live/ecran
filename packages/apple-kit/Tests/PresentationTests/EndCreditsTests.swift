import Domain
@testable import Presentation
import Testing

@Suite struct EndCreditsTests {
    /// The chapters of a Netflix file, as its releases have them.
    private let netflix = [Chapter(start: 0, name: "Part 01"), Chapter(start: 182, name: "Intro"),
                           Chapter(start: 270, name: "Part 02"), Chapter(start: 1422.5, name: "Credits")]

    @Test func theCreditsAreTheChapterTheFileCallsSo() {
        #expect(EndCredits.start(in: netflix, duration: 1512) == 1422.5)
        // In whatever order the engine lists them, and without an intro.
        #expect(EndCredits.start(in: netflix.reversed(), duration: 1512) == 1422.5)
        #expect(EndCredits.start(in: [Chapter(start: 0, name: "Part 01"), Chapter(start: 1300, name: "Credits")], duration: 1400) == 1300)
        for name in ["CREDITS", " credits ", "End Credits", "Closing Credits", "End-Titles", "Ending", "ED", "Outro"] {
            let chapters = [Chapter(start: 0, name: "Act 1"), Chapter(start: 1200, name: name)]
            #expect(EndCredits.start(in: chapters, duration: 1300) == 1200, "\(name)")
        }
    }

    @Test func aFileThatNamesNoCreditsHasNone() {
        #expect(EndCredits.start(in: [], duration: 1512) == nil)
        // A film's scenes, a disc's numbered chapters, chapters without names.
        #expect(EndCredits.start(in: [Chapter(start: 0, name: "Credits and Forward"), Chapter(start: 178, name: "Eye on the City")],
                                 duration: 7000) == nil)
        #expect(EndCredits.start(in: [Chapter(start: 0, name: "Chapter 01"), Chapter(start: 5000, name: "Chapter 12")],
                                 duration: 7000) == nil)
        #expect(EndCredits.start(in: [Chapter(start: 0), Chapter(start: 6000)], duration: 7000) == nil)
        // The name has to be the credits', whole: no "close enough".
        #expect(EndCredits.start(in: [Chapter(start: 0, name: "Part 01"), Chapter(start: 6000, name: "Credits Scene")],
                                 duration: 7000) == nil)
        #expect(EndCredits.start(in: [Chapter(start: 0, name: "Part 01"), Chapter(start: 6000, name: "Opening Credits")],
                                 duration: 7000) == nil)
    }

    @Test func creditsBelongToTheSecondHalfOfAFileWhoseLengthIsKnown() {
        // The opening's credits, named like the closing ones.
        #expect(EndCredits.start(in: [Chapter(start: 30, name: "Credits"), Chapter(start: 120, name: "Part 01")], duration: 1500) == nil)
        // Until the file's length is known nothing is said.
        #expect(EndCredits.start(in: netflix, duration: 0) == nil)
        // Two seconds before the end are the end.
        #expect(EndCredits.start(in: [Chapter(start: 0, name: "Part 01"), Chapter(start: 1498, name: "Credits")], duration: 1500) == nil)
        // Of several, the last.
        let two = [Chapter(start: 0, name: "Part 01"), Chapter(start: 1000, name: "Ending"), Chapter(start: 1100, name: "Part 02"),
                   Chapter(start: 1400, name: "Credits")]
        #expect(EndCredits.start(in: two, duration: 1500) == 1400)
    }
}
