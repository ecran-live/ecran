import Foundation
import Testing
import TestSupport
@testable import Releases

/// The update feed as an app asks it: where, how much, how often, and
/// what is made of an answer.
@Suite struct UpdateFeedTests {
    private func version(_ written: String) throws -> ReleaseVersion { try #require(ReleaseVersion(written)) }

    @Test func theFeedIsOneHostAskedEncrypted() throws {
        #expect(UpdateFeed.address(of: .stable).absoluteString == "https://updates.ecran.live/stable.txt")
        #expect(UpdateFeed.address(of: .beta).absoluteString == "https://updates.ecran.live/beta.txt")
        let beta = try version("0.1.0-beta.4")
        let file = ReleaseFile(name: Install.image(of: beta), size: 1, sha256: "")
        #expect(UpdateFeed.address(of: file, in: beta).absoluteString
            == "https://updates.ecran.live/releases/0.1.0-beta.4/ecran-0.1.0-beta.4-macos.dmg")
        // A name is a part of the path and never another address.
        let odd = UpdateFeed.address(of: ReleaseFile(name: "../../other?x=1#y", size: 1, sha256: ""), in: beta)
        #expect(odd.host == "updates.ecran.live" && odd.scheme == "https" && odd.query == nil && odd.fragment == nil)
    }

    @Test func whatAnAskSaysItIsNamesNoVersion() {
        let said = UpdateFeed.asker(on: "macOS")
        #expect(said == "Ecran-macOS (https://ecran.live)")
        #expect(!said.contains { $0.isNumber })
    }

    @Test func anAnswerIsAListOnlyWhereItsSignatureHoldsAndItsKindIsTheOneAsked() throws {
        let key = TestSigner()
        let list = aReleaseList("0.2.0")
        let release = try UpdateFeed.read(key.answer(list), of: .stable, by: key.keys)
        #expect(release.version.description == "0.2.0" && release.files.count == 3)

        // Signed by a key the build does not carry, for another use, or
        // not at all: nothing of it is read.
        #expect(throws: NotHeard.notSigned) { try UpdateFeed.read(TestSigner().answer(list), of: .stable, by: key.keys) }
        #expect(throws: NotHeard.notSigned) { try UpdateFeed.read(key.answer(list, for: "ecran-dry-run"), of: .stable, by: key.keys) }
        #expect(throws: NotHeard.notSigned) { try UpdateFeed.read(list, of: .stable, by: key.keys) }
        #expect(throws: NotHeard.notSigned) { try UpdateFeed.read(aReleaseList("0.2.1") + key.sign(list), of: .stable, by: key.keys) }
        // The project's own keys signed nothing a test made.
        #expect(throws: NotHeard.notSigned) { try UpdateFeed.read(key.answer(list), of: .stable) }
        // Signed, and no list.
        let words = Data("not a list\n".utf8)
        #expect(throws: NotHeard.noList) { try UpdateFeed.read(key.answer(words), of: .stable, by: key.keys) }
        // A list at the address of the other kind, signed by the same key.
        let beta = aReleaseList("0.2.1-beta.1")
        #expect(throws: NotHeard.otherKind) { try UpdateFeed.read(key.answer(beta), of: .stable, by: key.keys) }
        #expect(throws: NotHeard.otherKind) { try UpdateFeed.read(key.answer(list), of: .beta, by: key.keys) }
        #expect(try UpdateFeed.read(key.answer(beta), of: .beta, by: key.keys).version.isBeta)
        // More than an answer is: not looked at.
        let long = key.answer(list) + Data(repeating: 0x0A, count: UpdateFeed.answerMost)
        #expect(throws: NotHeard.tooLarge) { try UpdateFeed.read(long, of: .stable, by: key.keys) }
    }

    @Test func theFeedDoesNotTakeBackWhatItSaid() throws {
        let name: (ReleaseVersion) -> String? = { Install.image(of: $0) }
        let held = HeldRelease(try #require(Release(aReleaseList("0.2.0"))), installed: "ecran-0.2.0-macos.dmg")
        #expect(held.file?.name == "ecran-0.2.0-macos.dmg")
        // A newer one is taken, with the line of the file installed here.
        let after: Release = try #require(Release(aReleaseList("0.2.1"))), same: Release = try #require(Release(aReleaseList("0.2.0")))
        let newer = try UpdateFeed.taking(after, over: held, installed: name)
        #expect(newer.version.description == "0.2.1" && newer.file?.name == "ecran-0.2.1-macos.dmg")
        // The same again is taken.
        #expect(try UpdateFeed.taking(same, over: held, installed: name) == held)
        // An older one is not, and neither is "none" where one was held.
        let older: Release = try #require(Release(aReleaseList("0.1.9")))
        #expect(throws: NotHeard.older) { try UpdateFeed.taking(older, over: held, installed: name) }
        #expect(throws: NotHeard.nothingToGive) { try UpdateFeed.taking(nil, over: held, installed: name) }
        // None where none was held: no release of the kind is out yet.
        #expect(try UpdateFeed.taking(nil, over: .none, installed: name).isNone)
    }

    @Test func theFeedIsAskedOnceADayAndAMinuteApartAtTheLeast() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func due(asked: (ago: TimeInterval, heard: Bool)?, began: TimeInterval? = nil, wanted: Bool = false) -> Bool {
            UpdateFeed.isDue(at: now, asked: asked.map { UpdateAsk(at: now.addingTimeInterval(-$0.ago), heard: $0.heard) },
                             began: began.map { now.addingTimeInterval(-$0) }, wanted: wanted ? now : nil)
        }
        // Never asked: now.
        #expect(due(asked: nil))
        // A day after an ask that learnt what there is, and not before:
        // an app is opened many times a day.
        #expect(!due(asked: (60, true)))
        #expect(!due(asked: (24 * 3600 - 1, true)))
        #expect(due(asked: (24 * 3600, true)))
        // An hour after one that did not.
        #expect(!due(asked: (3599, false)))
        #expect(due(asked: (3600, false)))
        // A press asks before its time, a minute after the last began.
        #expect(due(asked: (120, true), began: 120, wanted: true))
        #expect(!due(asked: (30, true), began: 59, wanted: true))
        #expect(due(asked: (30, true), began: 60, wanted: true))
        // The app was opened again since: the minute is counted from the
        // ask that is kept.
        #expect(!due(asked: (59, true), wanted: true))
        #expect(due(asked: (60, true), wanted: true))
        // A clock that was set back does not put the asking off for good.
        #expect(due(asked: (-7 * 24 * 3600, true)))
        #expect(due(asked: (-7 * 24 * 3600, true), began: -7 * 24 * 3600, wanted: true))
    }

    @Test func aFileIsFetchedWhereItIsToldOfAndNotKeptAndIsReadyOnceItIs() throws {
        let own = try version("0.2.0")
        let release = try #require(Release(aReleaseList("0.2.1")))
        let stable = HeldRelease(release, installed: "ecran-0.2.1-macos.dmg")
        var updates = Updates(own: own, check: .all, channel: .stable, installs: true).hearing(stable: stable, beta: .none)
        #expect(updates.toFetch == release.version && !updates.isReady)
        updates.fetched = release.version
        #expect(updates.toFetch == nil && updates.isReady)
        // What is kept stays through another hearing of the same lists,
        // and is ready no longer once another version is told of.
        #expect(updates.hearing(stable: stable, beta: .none).isReady)
        let newer = HeldRelease(try #require(Release(aReleaseList("0.2.2"))), installed: "ecran-0.2.2-macos.dmg")
        let overtaken = updates.hearing(stable: newer, beta: .none)
        #expect(!overtaken.isReady && overtaken.toFetch?.description == "0.2.2")

        // Nothing is fetched where nothing installs, where the list names
        // no file, or where nothing is told of.
        #expect(Updates(own: own, check: .all, channel: .stable).hearing(stable: stable, beta: .none).toFetch == nil)
        let without = HeldRelease(try #require(Release(aReleaseList("0.2.1", image: nil))), installed: "ecran-0.2.1-macos.dmg")
        #expect(Updates(own: own, check: .all, channel: .stable, installs: true).hearing(stable: without, beta: .none).toFetch == nil)
        #expect(Updates(own: own, check: .security, channel: .stable, installs: true).hearing(stable: stable, beta: .none).toFetch == nil)
        #expect(Updates(own: own, check: .off, channel: .stable, installs: true).hearing(stable: stable, beta: .none).toFetch == nil)
    }

    @Test func aVersionIsInstalledAtAQuitOnceAndOnlyWhereThatWasChosen() throws {
        let release = try #require(Release(aReleaseList("0.2.1")))
        var updates = Updates(own: try version("0.2.0"), check: .all, channel: .stable, installs: true)
            .hearing(stable: HeldRelease(release, installed: "ecran-0.2.1-macos.dmg"), beta: .none)
        // Not before its file is kept.
        #expect(!updates.installsAtQuit(chosen: true, tried: .none))
        updates.fetched = release.version
        #expect(updates.installsAtQuit(chosen: true, tried: .none))
        #expect(!updates.installsAtQuit(chosen: false, tried: .none))
        // One try a version by itself; an older version's try is no try of this one.
        #expect(!updates.installsAtQuit(chosen: true, tried: release.version))
        #expect(updates.installsAtQuit(chosen: true, tried: try version("0.2.0")))
    }

    @Test func untilSomebodyChoosesAnAppFollowsTheKindItIsItself() throws {
        #expect(UpdateChoice.first(for: try version("0.1.0")) == UpdateChoice(check: .all, channel: .stable, fetches: true, installsAtQuit: true))
        #expect(UpdateChoice.first(for: try version("0.1.0-beta.3")).channel == .beta)
    }

    @Test func howAnAskOfTheInstallerEndedIsOneWord() {
        let all: [InstallAnswer] = [.waits, .silent] + NotInstalled.allCases.map(InstallAnswer.not)
        #expect(Set(all.map(\.word)).count == all.count)
        for answer in all { #expect(InstallAnswer(word: answer.word) == answer) }
        #expect(InstallAnswer(word: "anything else") == nil)
        // What the installer itself answers: nothing where the newer app
        // waits, one of its words, and anything else is no answer.
        #expect(InstallAnswer(answered: nil) == .waits)
        #expect(InstallAnswer(answered: "not-the-image") == .not(.notTheImage))
        #expect(InstallAnswer(answered: "waits") == .silent)
        #expect(InstallAnswer(answered: "") == .silent)
    }
}
