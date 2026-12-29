@testable import Presentation
import Testing

@Suite struct ResumePointTests {
    @Test func aPlayStoppedInTheMiddleIsComeBackTo() {
        #expect(ResumePoint.verdict(position: 600, duration: 1682) == .resume(600))
    }

    @Test func thirtySecondsInIsTooEarlyToMatter() {
        #expect(ResumePoint.verdict(position: 29, duration: 1682) == .tooEarly)
    }

    @Test func theLastMinuteCountsAsWatched() {
        #expect(ResumePoint.verdict(position: 1625, duration: 1682) == .watched)
        #expect(ResumePoint.verdict(position: 1620, duration: 1682) == .resume(1620))
    }

    @Test func aFilmsCreditsCountAsWatched() {
        // 3 % of two hours is 3 min 36 s.
        #expect(ResumePoint.verdict(position: 7000, duration: 7200) == .watched)
        #expect(ResumePoint.verdict(position: 6900, duration: 7200) == .resume(6900))
    }

    @Test func whereTheFileNamesItsCreditsReachingThemCountsAsWatched() {
        // Credits a minute and a half long: watched from their first second.
        #expect(ResumePoint.verdict(position: 1421, duration: 1512, credits: 1422) == .resume(1421))
        #expect(ResumePoint.verdict(position: 1422, duration: 1512, credits: 1422) == .watched)
        // Short credits change nothing: the last minute counts as before.
        #expect(ResumePoint.verdict(position: 1460, duration: 1512, credits: 1500) == .watched)
        // A file that names none is judged as before.
        #expect(ResumePoint.verdict(position: 1430, duration: 1512, credits: nil) == .resume(1430))
    }

    @Test func withoutADurationNothingIsKept() {
        #expect(ResumePoint.verdict(position: 600, duration: 0) == .tooEarly)
    }
}
