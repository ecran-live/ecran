@testable import Presentation
import Testing

@Suite struct SkipsByItselfTests {
    private let bySound = Skippable(kind: .intro, start: 118.5, end: 162, origin: .sound, agreed: 2)
    private let byChapters = Skippable(kind: .intro, start: 40, end: 130, origin: .chapters)
    private let byCrowd = Skippable(kind: .intro, start: 124, end: 170, origin: .crowd)

    @Test func offItNeverDoes() {
        var rule = SkipsByItself(isOn: false)
        #expect(rule.verdict(for: bySound, at: 120, resumedAt: nil, runs: true) == nil)
        #expect(!rule.isOver)
    }

    @Test func aPlayThatRunsIntoItsIntroGoesPastItOnce() {
        var rule = SkipsByItself(isOn: true)
        #expect(rule.verdict(for: bySound, at: 100, resumedAt: nil, runs: true) == nil)
        #expect(rule.verdict(for: bySound, at: 118.6, resumedAt: nil, runs: true) == .skip)
        // Back in it later, by whatever way: the button's.
        #expect(rule.verdict(for: bySound, at: 125, resumedAt: nil, runs: true) == nil)
        #expect(rule.isOver)
        // The file's own chapters are as good a word.
        var other = SkipsByItself(isOn: true)
        #expect(other.verdict(for: byChapters, at: 41, resumedAt: nil, runs: true) == .skip)
    }

    @Test func itsTimesMayComeWhileItPlaysAndAJumpForwardMayLandInIt() {
        var late = SkipsByItself(isOn: true)
        #expect(late.verdict(for: nil, at: 125, resumedAt: nil, runs: true) == nil)
        #expect(late.verdict(for: bySound, at: 140, resumedAt: nil, runs: true) == .skip)
        var forward = SkipsByItself(isOn: true)
        forward.jumped(to: 122, forward: true)
        #expect(forward.verdict(for: bySound, at: 122, resumedAt: nil, runs: true) == .skip)
        // Not in its last two seconds: there is nothing left to go past.
        var atItsEnd = SkipsByItself(isOn: true)
        #expect(atItsEnd.verdict(for: bySound, at: 160.5, resumedAt: nil, runs: true) == nil)
    }

    @Test func theCrowdsWordIsNeverEnoughAndARecapIsNeverSkipped() {
        var rule = SkipsByItself(isOn: true)
        #expect(rule.verdict(for: byCrowd, at: 130, resumedAt: nil, runs: true) == nil)
        let recap = Skippable(kind: .recap, start: 0, end: 40, origin: .chapters)
        #expect(rule.verdict(for: recap, at: 5, resumedAt: nil, runs: true) == nil)
        // A surer word that comes later still counts.
        #expect(rule.verdict(for: bySound, at: 130, resumedAt: nil, runs: true) == .skip)
    }

    /// Two episodes alone can share a moment of the scene before the
    /// intro: by sound it takes two others that begin it at the same
    /// place, and with fewer the button is all there is.
    @Test func bySoundItTakesTwoOtherEpisodesThatAgree() {
        for agreed in [0, 1] {
            var rule = SkipsByItself(isOn: true)
            let intro = Skippable(kind: .intro, start: 118.5, end: 162, origin: .sound, agreed: agreed)
            #expect(rule.verdict(for: intro, at: 100, resumedAt: nil, runs: true) == nil)
            #expect(rule.verdict(for: intro, at: 120, resumedAt: nil, runs: true)
                == .leave("only \(agreed) other episode(s) agree on where it begins"))
            // Said once, and the button's from there on.
            #expect(rule.verdict(for: intro, at: 121, resumedAt: nil, runs: true) == nil)
            #expect(rule.isOver)
        }
        var enough = SkipsByItself(isOn: true)
        #expect(enough.verdict(for: Skippable(kind: .intro, start: 118.5, end: 162, origin: .sound, agreed: 2), at: 120,
                               resumedAt: nil, runs: true) == .skip)
        // The file's own chapters need nobody to agree.
        var chapters = SkipsByItself(isOn: true)
        #expect(chapters.verdict(for: byChapters, at: 41, resumedAt: nil, runs: true) == .skip)
    }

    @Test func whoeverWentBackIntoItWatchesIt() {
        var rule = SkipsByItself(isOn: true)
        rule.jumped(to: 150, forward: false)
        #expect(rule.verdict(for: bySound, at: 150, resumedAt: nil, runs: true) == .leave("somebody went back into it"))
        #expect(rule.verdict(for: bySound, at: 151, resumedAt: nil, runs: true) == nil)
        // Back to before it is running into it again.
        var before = SkipsByItself(isOn: true)
        before.jumped(to: 100, forward: false)
        #expect(before.verdict(for: bySound, at: 119, resumedAt: nil, runs: true) == .skip)
    }

    @Test func aPlayTakenUpAgainInsideItIsLeftThere() {
        var inside = SkipsByItself(isOn: true)
        #expect(inside.verdict(for: bySound, at: 140, resumedAt: 140, runs: true) == .leave("the play was taken up again inside it"))
        // At its very start it runs into it.
        var atStart = SkipsByItself(isOn: true)
        #expect(atStart.verdict(for: bySound, at: 121, resumedAt: 121, runs: true) == .skip)
        // Taken up again inside it, then back to before it by the remote: it runs into it.
        var back = SkipsByItself(isOn: true)
        back.jumped(to: 100, forward: false)
        #expect(back.verdict(for: bySound, at: 119, resumedAt: 140, runs: true) == .skip)
    }

    @Test func itWaitsWhileThePictureStandsAndAPressOfTheButtonEndsIt() {
        var rule = SkipsByItself(isOn: true)
        #expect(rule.verdict(for: bySound, at: 120, resumedAt: nil, runs: false) == nil)
        #expect(!rule.isOver)
        #expect(rule.verdict(for: bySound, at: 120, resumedAt: nil, runs: true) == .skip)
        var pressed = SkipsByItself(isOn: true)
        pressed.pressed()
        #expect(pressed.verdict(for: bySound, at: 120, resumedAt: nil, runs: true) == nil)
    }
}
