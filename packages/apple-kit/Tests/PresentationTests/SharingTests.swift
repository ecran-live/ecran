import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The history shared with a service outside this Apple TV: the
/// account, what is told, what is read back, and the sign-in.
private let sharingT0 = Date(timeIntervalSince1970: 1_797_000_000)

@MainActor
@Suite struct SharingTests {
    private nonisolated static var t0: Date { sharingT0 }
    private nonisolated static var pass: SharingPass { SharingPass(access: "a1", renewal: "r1", expires: sharingT0.addingTimeInterval(86400)) }
    private static let ultron = Title(id: "tt2395427", kind: .film, name: "Avengers: Age of Ultron", year: "2015")
    private static let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private static let film = Playable.film(titleID: ultron.id)

    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value = sharingT0
        var now: Date {
            get { lock.withLock { value } }
            set { lock.withLock { value = newValue } }
        }
    }

    @MainActor
    private final class Rig {
        let keep: MemorySharingKeep
        let service: FakeHistorySharing
        let log = RecordingLog()
        let history = MemoryWatchHistory()
        let clock = Clock()
        let account: SharedAccount
        let plays: SharedPlays
        let elsewhere: Elsewhere

        init(signedIn: Bool = true, service: FakeHistorySharing = FakeHistorySharing(), marks: SharingMarks = SharingMarks(),
             catalogue: FakeCatalogue = FakeCatalogue()) {
            keep = MemorySharingKeep(account: signedIn ? SharingAccount(pass: SharingTests.pass, name: "sofa") : nil, marks: marks)
            self.service = service
            let clock = clock
            account = SharedAccount(keep: keep, service: service, log: log, viewer: "Everyone") { clock.now }
            plays = SharedPlays(account: account, keep: keep, service: service, log: log) { _ in }
            elsewhere = Elsewhere(account: account, keep: keep, service: service, history: history, catalogue: catalogue, log: log) { clock.now }
        }

        func said(_ line: String) -> Bool { log.lines.contains("sharing: \(line)") }
    }

    private func play(_ part: Double) -> SharedPlay { SharedPlay(playable: Self.film, title: Self.ultron, part: part) }

    // MARK: the account

    @Test func aPassWithTimeLeftIsUsedAsItIsAndOneAboutToRunOutIsRenewedAndKeptFirst() async throws {
        let rig = Rig(service: FakeHistorySharing(onRenew: { _ in SharingPass(access: "a2", renewal: "r2", expires: SharingTests.t0.addingTimeInterval(2 * 86400)) }))
        #expect(try await rig.account.with { $0.access } == "a1")
        #expect(rig.service.calls.isEmpty)
        rig.clock.now = Self.t0.addingTimeInterval(86400 - 300)
        #expect(try await rig.account.with { $0.access } == "a2")
        #expect(rig.keep.account()?.pass.renewal == "r2")
        #expect(rig.keep.account()?.name == "sofa")
        #expect(rig.service.calls == ["renew"])
    }

    @Test func aPassTheServiceRefusesIsRenewedOnceAndTheWorkDoneAgain() async throws {
        let rig = Rig(service: FakeHistorySharing(onRenew: { _ in SharingPass(access: "a2", renewal: "r2", expires: SharingTests.t0.addingTimeInterval(86400)) }))
        let got = try await rig.account.with { pass -> String in
            if pass.access == "a1" { throw Failure("refused", .signedOut, from: .sharing) }
            return pass.access
        }
        #expect(got == "a2")
    }

    @Test func aRenewalTheServiceRefusesSignsTheProfileOutAndSaysSo() async throws {
        let rig = Rig(service: FakeHistorySharing(onRenew: { _ in throw Failure("refused", .signedOut, from: .sharing) }))
        rig.clock.now = Self.t0.addingTimeInterval(86400)
        #expect(try await rig.account.with { $0.access } == nil)
        #expect(rig.keep.account() == nil)
        #expect(rig.said("the service no longer takes the sign-in of Everyone: signed out here, until somebody signs in again in the settings"))
    }

    @Test func aRenewalThatGetsNoAnswerLeavesThePassAsItIs() async throws {
        let rig = Rig(service: FakeHistorySharing(onRenew: { _ in throw Failure("Trakt did not answer within 15 s.", .timedOut(seconds: 15), from: .sharing) }))
        rig.clock.now = Self.t0.addingTimeInterval(86400)
        #expect(try await rig.account.with { $0.access } == nil)
        #expect(rig.keep.account()?.pass == Self.pass)
    }

    // MARK: what is told

    @Test func aPlayIsToldInOrderWithThePassAndNothingWhereNobodyIsSignedIn() async {
        let rig = Rig()
        rig.plays.tell(.playing, of: play(0), at: Self.t0)
        await rig.plays.settled()
        rig.plays.tell(.left, of: play(0.4), at: Self.t0)
        await rig.plays.settled()
        #expect(rig.service.told == [.init(moment: .playing, play: play(0), access: "a1"), .init(moment: .left, play: play(0.4), access: "a1")])
        #expect(rig.said("told that Avengers: Age of Ultron was left 40 % in"))
        let nobody = Rig(signedIn: false)
        nobody.plays.tell(.playing, of: play(0), at: Self.t0)
        await nobody.plays.settled()
        #expect(nobody.service.told.isEmpty && nobody.log.lines.isEmpty)
    }

    @Test func aMomentOvertakenBeforeItWasSentIsNotSentButAFinishedOneAlwaysIs() async {
        let rig = Rig()
        // Told in one go, before anything could be sent.
        rig.plays.tell(.playing, of: play(0.1), at: Self.t0)
        rig.plays.tell(.left, of: play(0.2), at: Self.t0)
        rig.plays.tell(.playing, of: play(0.2), at: Self.t0)
        rig.plays.tell(.finished, of: play(0.97), at: Self.t0)
        rig.plays.tell(.playing, of: play(0), at: Self.t0)
        await rig.plays.settled()
        let moments = rig.service.told.map(\.moment)
        #expect(moments.contains(.finished))
        #expect(moments.last == .playing)
        #expect(moments.count <= 3, "what was overtaken was not sent: \(moments)")
    }

    @Test func aFinishedPlayThatCouldNotBeToldIsKeptAndALeftOneIsOnlySaid() async {
        let rig = Rig(service: FakeHistorySharing(onTell: { _, _, _ in throw Failure("Trakt did not answer within 15 s.", .timedOut(seconds: 15), from: .sharing) }))
        rig.plays.tell(.left, of: play(0.4), at: Self.t0)
        await rig.plays.settled()
        #expect(rig.keep.untold().isEmpty)
        #expect(rig.said("not told that Avengers: Age of Ultron was left 40 % in: Trakt did not answer within 15 s."))
        rig.plays.tell(.finished, of: play(0.97), at: Self.t0.addingTimeInterval(60))
        await rig.plays.settled()
        #expect(rig.keep.untold() == [UntoldFinish(playable: Self.film, at: Self.t0.addingTimeInterval(60))])
    }

    @Test func aPlayTheServiceDoesNotKnowIsNotToldAndNotKept() async {
        let rig = Rig(service: FakeHistorySharing(onTell: { _, _, _ in throw Failure("Trakt does not know this film or episode.", .notKnownThere, from: .sharing) }))
        let episode = SharedPlay(playable: .episode(seriesID: Self.friends.id, season: 6, number: 13), title: Self.friends, part: 1)
        rig.plays.tell(.finished, of: episode, at: Self.t0)
        await rig.plays.settled()
        #expect(rig.keep.untold().isEmpty)
        #expect(rig.said("the service does not know Friends S6E13: nothing is told of it, and nothing is guessed"))
    }

    // MARK: what is read back

    private func finishedElsewhere(_ playable: Playable = SharingTests.film, at: Date) -> PlayedElsewhere {
        PlayedElsewhere(playable: playable, name: "Avengers: Age of Ultron", state: .finished, at: at)
    }

    @Test func whatWasFinishedAndLeftElsewhereIsTakenIntoTheHistoryAndTheMarksKept() async {
        let marks = SharingMarks(finished: Self.t0, left: Self.t0.addingTimeInterval(-100))
        let infinity = Playable.film(titleID: "tt4154756")
        let service = FakeHistorySharing(marks: marks, finished: [finishedElsewhere(at: Self.t0)],
                                         left: [PlayedElsewhere(playable: infinity, name: "Avengers: Infinity War", state: .left(part: 0.5, runtime: 9000),
                                                                at: Self.t0.addingTimeInterval(-100))])
        let rig = Rig(service: service, catalogue: FakeCatalogue(onDetail: { asked in
            TitleDetail(title: Title(id: asked.id, kind: asked.kind, name: asked.name, poster: URL(string: "https://img.test/\(asked.id).jpg")))
        }))
        let outcome = await rig.elsewhere.look()
        #expect(outcome.taken == 2 && outcome.changedTheHistory)
        #expect(rig.history.entry(of: Self.film)?.watched == true)
        #expect(rig.history.entry(of: Self.film)?.title?.poster != nil, "the catalogue's own title, with its picture")
        #expect(rig.history.entry(of: infinity)?.resumePosition == 4500)
        #expect(rig.keep.marks() == marks)
        #expect(rig.service.calls == ["marks", "finished since ever", "left"])
        #expect(rig.said("2 play(s) on other devices since the last look: 2 taken into this device's history, 0 known here already, "
                + "0 of episodes the catalogue does not list, 0 place(s) with nothing to count them against"))
    }

    @Test func whereNothingChangedOnlyTheMarksAreAskedForAndALookSoonAfterAsksNothing() async {
        let marks = SharingMarks(finished: Self.t0, left: Self.t0)
        let rig = Rig(service: FakeHistorySharing(marks: marks), marks: marks)
        #expect(await rig.elsewhere.look() == Elsewhere.Outcome())
        #expect(rig.service.calls == ["marks"])
        rig.clock.now = Self.t0.addingTimeInterval(120)
        await rig.elsewhere.look()
        #expect(rig.service.calls == ["marks"], "not again within five minutes")
        rig.clock.now = Self.t0.addingTimeInterval(301)
        await rig.elsewhere.look()
        #expect(rig.service.calls == ["marks", "marks"])
        await rig.elsewhere.look(anyway: true)
        #expect(rig.service.calls.count == 3)
    }

    @Test func onlyWhatIsNewsSinceTheLastLookIsJudgedSoACardTakenOffHereStaysOff() async {
        // The place was read at the last look, and its card taken off "Continue watching" since.
        let kept = SharingMarks(finished: Self.t0.addingTimeInterval(-500), left: Self.t0.addingTimeInterval(-100))
        let now = SharingMarks(finished: Self.t0, left: Self.t0.addingTimeInterval(-100))
        let service = FakeHistorySharing(marks: now, finished: [finishedElsewhere(at: Self.t0), finishedElsewhere(.film(titleID: "tt0848228"), at: Self.t0.addingTimeInterval(-500))],
                                         left: [PlayedElsewhere(playable: .film(titleID: "tt4154756"), name: "x", state: .left(part: 0.5, runtime: 9000),
                                                                at: Self.t0.addingTimeInterval(-100))])
        let rig = Rig(service: service, marks: kept)
        let outcome = await rig.elsewhere.look()
        #expect(outcome.taken == 1)
        #expect(rig.history.entries().map(\.playable) == [Self.film])
        #expect(rig.service.calls == ["marks", "finished since \(Int(kept.finished!.timeIntervalSince1970))"], "the places did not change: not asked for")
    }

    @Test func thisAppleTVsOwnPlayComeBackFromTheServiceChangesNothing() async {
        let rig = Rig(service: FakeHistorySharing(marks: SharingMarks(finished: Self.t0), finished: [finishedElsewhere(at: Self.t0)]))
        let own = WatchEntry(playable: Self.film, title: Self.ultron, position: 0, duration: 8478, watched: true, at: Self.t0.addingTimeInterval(-2), release: "A.Release")
        rig.history.record(own)
        let outcome = await rig.elsewhere.look()
        #expect(outcome.taken == 0 && outcome.knownHere == 1)
        #expect(rig.history.entry(of: Self.film) == own)
    }

    @Test func whatCouldNotBeToldIsToldBeforeAnythingIsRead() async {
        let rig = Rig()
        let untold = [UntoldFinish(playable: Self.film, at: Self.t0.addingTimeInterval(-3600))]
        rig.keep.keep(untold: untold)
        await rig.elsewhere.look()
        #expect(rig.service.finishesTold == [untold])
        #expect(rig.keep.untold().isEmpty)
        #expect(rig.said("1 finished play(s) that could not be told when they ended were told now, with when they were"))
    }

    @Test func aServiceThatCannotBeReadLeavesTheHistoryAndTheMarksAsTheyWere() async {
        let service = FakeHistorySharing()
        service.marksNow = .failure(Failure("Trakt did not answer within 15 s.", .timedOut(seconds: 15), from: .sharing))
        let rig = Rig(service: service)
        #expect(await rig.elsewhere.look() == Elsewhere.Outcome())
        #expect(rig.keep.marks() == SharingMarks())
        #expect(rig.said("what was played on other devices was not read: Trakt did not answer within 15 s."))
        let nobody = Rig(signedIn: false)
        await nobody.elsewhere.look()
        #expect(nobody.service.calls.isEmpty && nobody.log.lines.isEmpty)
    }

    // MARK: the sign-in

    private nonisolated static let code = SignInCode(secret: "device-secret", code: "5055CC52", address: URL(string: "https://auth.trakt.tv/activate")!,
                                         expires: t0.addingTimeInterval(600), every: 5)

    private func model(_ service: FakeHistorySharing?, keep: MemorySharingKeep = MemorySharingKeep(), log: RecordingLog = RecordingLog(),
                       clock: Clock = Clock(), signedIn: @escaping @MainActor () -> Void = {}) -> SharingModel {
        SharingModel(keep: keep, service: service, log: log, viewer: "Everyone", now: { clock.now },
                     pause: { seconds in clock.now = clock.now.addingTimeInterval(seconds) }, signedIn: signedIn)
    }

    @Test func aBuildWithNoAppOfTheServicesSaysSoAndHasNothingToPress() {
        let model = model(nil)
        #expect(model.state == .notSetUp)
        #expect(model.action == nil)
        #expect(model.summary == "This build was given no Trakt app of its own, so there is nothing to sign in with.")
        model.act()
        #expect(model.state == .notSetUp)
    }

    @Test func theCodeIsShownAndAskedAboutUntilSomebodyEntersItThenTheAccountIsKept() async {
        let keep = MemorySharingKeep(marks: SharingMarks(finished: Self.t0))
        let log = RecordingLog()
        let service = FakeHistorySharing(code: .success(Self.code), steps: [.waiting, .waiting, .signedIn(Self.pass)])
        var told = 0
        let model = model(service, keep: keep, log: log) { told += 1 }
        #expect(model.state == .signedOut)
        #expect(model.action == "Sign in to Trakt")
        model.act()
        #expect(model.state == .asking)
        #expect(model.action == "Cancel")
        await model.signing?.value
        #expect(model.state == .signedIn(name: "sofa"))
        #expect(model.summary.hasPrefix("Signed in as sofa."))
        #expect(model.action == "Sign out of Trakt")
        #expect(keep.account() == SharingAccount(pass: Self.pass, name: "sofa"))
        #expect(keep.marks() == SharingMarks(), "another account's marks are not this one's")
        #expect(service.calls == ["code", "step", "step", "step", "name"])
        #expect(told == 1)
        #expect(log.lines.contains("sharing: Everyone signed in as sofa"))
        #expect(!log.lines.contains { $0.contains("device-secret") || $0.contains("a1") }, "no code and no pass in the log")
    }

    @Test func aCodeNobodyEntersRunsOutAndARefusalIsSaid() async {
        let unanswered = model(FakeHistorySharing(code: .success(Self.code), steps: [.waiting]))
        unanswered.signIn()
        await unanswered.signing?.value
        #expect(unanswered.state == .failed("The code ran out before it was entered. Sign in again for a new one."))
        #expect(unanswered.action == "Sign in to Trakt")
        let refused = model(FakeHistorySharing(code: .success(Self.code), steps: [.waiting, .refused]))
        refused.signIn()
        await refused.signing?.value
        #expect(refused.state == .failed("The sign-in was refused on the other device."))
    }

    @Test func aServiceThatGivesNoCodeIsSaidInWords() async {
        let model = model(FakeHistorySharing(code: .failure(Failure("Trakt did not answer within 15 s.", .timedOut(seconds: 15), from: .sharing))))
        model.signIn()
        await model.signing?.value
        #expect(model.state == .failed("Trakt did not answer within 15 s."))
    }

    @Test func signingOutForgetsTheAccountHereAndGivesThePassBack() async {
        let keep = MemorySharingKeep(account: SharingAccount(pass: Self.pass, name: "sofa"))
        let service = FakeHistorySharing()
        let model = model(service, keep: keep)
        #expect(model.state == .signedIn(name: "sofa"))
        model.act()
        #expect(model.state == .signedOut)
        #expect(keep.account() == nil)
        for _ in 0..<50 where service.calls.isEmpty { await Task.yield() }
        #expect(service.calls == ["signOut"])
    }
}
