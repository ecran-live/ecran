import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Releases
import Testing
import TestSupport

/// A newer version of the app itself: what is asked, fetched, kept and
/// handed to the installer, and what is said of it.
@MainActor
@Suite struct UpdatesModelTests {
    /// Everything a model is made of, as a test has it.
    @MainActor
    final class Made {
        let key = TestSigner()
        let feed = FakeFeed()
        let images = MemoryImages()
        let keeping = MemoryUpdates()
        let log = RecordingLog()
        var installer = FakeInstaller()
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        var plays = false
        var quits = 0
        var phrases = Phrasebook.english

        /// A model of an app of this version: what an app makes as it
        /// starts, over what is kept.
        func model(_ own: String) async -> UpdatesModel {
            let model = UpdatesModel(own: ReleaseVersion(own) ?? .none, feed: feed, images: images, keeping: keeping, installer: installer,
                                     log: log, phrases: { [self] in phrases }, keys: key.keys, now: { [self] in now },
                                     plays: { [self] in plays }, quits: { [self] in quits += 1 })
            await model.begin()
            return model
        }

        /// The feed has a release of this version out, with its image.
        func release(_ version: String, safe: String = "0.0.1", image: Data? = Data("an image".utf8), has: Bool = true) {
            let kind: UpdateChannel = version.contains("beta") ? .beta : .stable
            feed.give(.answer(key.answer(aReleaseList(version, safe: safe, image: image))), of: kind)
            if let image, has { feed.have(image, as: "ecran-\(version)-macos.dmg") }
        }

        func later(_ seconds: TimeInterval) { now = now.addingTimeInterval(seconds) }
    }

    // MARK: the asking

    @Test func theFeedIsAskedOnceADayHoweverOftenTheAppIsOpened() async {
        let made = Made()
        made.release("0.2.0")
        let model = await made.model("0.2.0")
        #expect(model.asks && model.asking == "It has not asked the update feed yet. It asks once a day.")
        await model.tick()
        // A stable release that follows the stable ones asks for theirs alone.
        #expect(made.feed.asked == [.stable])
        #expect(model.news == "No newer version is out." && model.label == nil && model.foot == nil)
        // A minute later, and an hour: nobody is asked.
        for _ in 0..<3 {
            made.later(3600)
            await model.tick()
        }
        #expect(made.feed.asked == [.stable])
        // The app is opened again the same day: it knows when it asked.
        let again = await made.model("0.2.0")
        await again.tick()
        #expect(made.feed.asked == [.stable])
        #expect(again.news == "No newer version is out.")
        // A day after the ask.
        made.later(21 * 3600)
        await again.tick()
        #expect(made.feed.asked == [.stable, .stable])
    }

    @Test func anAskThatLearntNothingIsMadeAgainAfterAnHourAndSaysWhy() async {
        let made = Made()
        made.feed.give(.failure(.notReached), of: .stable)
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.notHeard == .notReached && model.news == nil)
        #expect(model.asking?.hasSuffix("and learnt nothing: the update feed could not be reached, or did not answer in time. It asks again within the hour.") == true)
        made.later(3599)
        await model.tick()
        #expect(made.feed.asked.count == 1)
        made.later(1)
        made.release("0.2.1")
        await model.tick()
        #expect(made.feed.asked.count == 2 && model.notHeard == nil)
        #expect(model.label == "0.2.1 is out")
        #expect(made.log.lines.contains("updates: the update feed was asked and nothing was learnt: not-reached"))
    }

    @Test func askNowAsksAMinuteApartAtTheLeast() async {
        let made = Made()
        made.release("0.2.0")
        let model = await made.model("0.2.0")
        await model.tick()
        made.later(30)
        await model.askNow()
        #expect(made.feed.asked.count == 1)
        made.later(30)
        await model.askNow()
        #expect(made.feed.asked.count == 2)
    }

    @Test func nothingOfAnAnswerIsReadOrKeptBeforeItsSignatureHolds() async {
        let made = Made()
        // Signed by a key the build does not carry.
        made.feed.give(.answer(TestSigner().answer(aReleaseList("0.9.0"))), of: .stable)
        made.feed.have(Data("an image".utf8), as: "ecran-0.9.0-macos.dmg")
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.notHeard == .notSigned && model.label == nil && model.news == nil && model.foot == nil)
        #expect(made.keeping.answer(of: .stable) == nil)
        #expect(made.feed.fetched.isEmpty && made.images.names.isEmpty)
        // Not signed at all.
        made.later(3600)
        made.feed.give(.answer(aReleaseList("0.9.0")), of: .stable)
        await model.tick()
        #expect(model.notHeard == .notSigned && made.keeping.answer(of: .stable) == nil)
    }

    @Test func aBetaAsksForBothKindsAndAStableReleaseOvertakesIt() async {
        let made = Made()
        made.release("0.2.0-beta.4")
        let model = await made.model("0.2.0-beta.3")
        // Until somebody chooses it follows the kind it is itself.
        #expect(model.choice.channel == .beta)
        await model.tick()
        #expect(made.feed.asked == [.stable, .beta])
        #expect(model.updates.told?.description == "0.2.0-beta.4")
        made.later(24 * 3600)
        made.release("0.2.0")
        await model.tick()
        #expect(model.updates.told?.description == "0.2.0")
        #expect(made.images.names == ["ecran-0.2.0-macos.dmg"])
    }

    @Test func aListIsNotTakenAtTheAddressOfTheOtherKindNorAnOlderOneInAHeldOnesPlace() async {
        let made = Made()
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.updates.told?.description == "0.2.1")
        // The feed gives an older list: what was held stands.
        made.later(24 * 3600)
        made.feed.give(.answer(made.key.answer(aReleaseList("0.2.0"))), of: .stable)
        await model.tick()
        #expect(model.notHeard == .older && model.updates.told?.description == "0.2.1")
        // And a beta's at the stable's address is a beta told to nobody.
        made.later(3600)
        made.feed.give(.answer(made.key.answer(aReleaseList("0.3.0-beta.1"))), of: .stable)
        await model.tick()
        #expect(model.notHeard == .otherKind && model.updates.told?.description == "0.2.1")
        // None where one was held: the feed took back what it said.
        made.later(3600)
        made.feed.give(.none, of: .stable)
        await model.tick()
        #expect(model.notHeard == .nothingToGive && model.updates.told?.description == "0.2.1")
    }

    @Test func whatWasHeldIsKeptAndHeldToItsSignatureAgainWhenItIsReadBack() async {
        let made = Made()
        made.release("0.2.1")
        let first = await made.model("0.2.0")
        await first.tick()
        #expect(made.keeping.answer(of: .stable) != nil)
        // The next start tells what was told before, without asking.
        made.later(60)
        let second = await made.model("0.2.0")
        #expect(second.label == "0.2.1 is out" && made.feed.asked.count == 1)
        #expect(second.updates.isReady)
        // What is kept was changed behind the app: it is no list.
        made.keeping.keep(TestSigner().answer(aReleaseList("0.9.0")), of: .stable)
        let third = await made.model("0.2.0")
        #expect(third.label == nil && made.keeping.answer(of: .stable) == nil)
        // And the file of a version nobody is told of goes.
        #expect(made.images.names.isEmpty)
    }

    @Test func aFileThatIsKeptIsHeldToItsLineAgainAtTheStart() async {
        let made = Made()
        made.release("0.2.1")
        let first = await made.model("0.2.0")
        await first.tick()
        #expect(first.updates.isReady)
        // Other bytes stand under the file's name when the app opens next.
        made.images.put(Data("an imagE".utf8), as: "ecran-0.2.1-macos.dmg")
        let second = await made.model("0.2.0")
        #expect(!second.updates.isReady && made.images.names.isEmpty && second.installButton == nil)
        #expect(second.atQuit() == nil)
    }

    @Test func theFileOfAVersionThatANewerOneOvertookGoes() async {
        let made = Made()
        made.keeping.keep(UpdateChoice(check: .all, channel: .stable, fetches: false, installsAtQuit: true))
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        await model.fetchNow()
        #expect(model.updates.isReady && made.images.names == ["ecran-0.2.1-macos.dmg"])
        made.later(24 * 3600)
        made.release("0.2.2")
        await model.tick()
        // Nothing fetches the newer one by itself here; the older one's
        // file is no longer the one to be had.
        #expect(model.label == "0.2.2 is out" && !model.updates.isReady && made.images.names.isEmpty)
        #expect(model.installButton == nil && model.fetchButton == "Fetch version 0.2.2")
    }

    @Test func aBuildThatIsNoReleaseOrThatNobodySignedAsksNobody() async {
        for (own, here) in [("0.0.0", Install.Here.installs), ("0.2.0", .nothing), ("not a version", .installs)] {
            let made = Made()
            made.installer = FakeInstaller(here: here)
            made.release("0.9.0")
            let model = await made.model(own)
            await model.tick()
            await model.askNow()
            #expect(!model.asks && made.feed.asked.isEmpty && made.feed.fetched.isEmpty, "\(own)")
            #expect(model.label == nil && model.news == nil && model.asking == nil && model.foot == nil && !model.hasChoices)
            // The version of no release is said of no build, wherever its installer says it stands.
            #expect(model.standing.hasPrefix("This Ecran is no release of the project's"), "\(own)")
        }
        let made = Made()
        made.installer = FakeInstaller(here: .nothing)
        let model = await made.model("0.2.0")
        #expect(model.standing.hasPrefix("This Ecran is no release of the project's"))
        // An installer that does not answer: nothing is asked either.
        made.installer = FakeInstaller(here: nil)
        let silent = await made.model("0.2.0")
        await silent.tick()
        #expect(!silent.asks && made.feed.asked.isEmpty)
        #expect(silent.standing.hasPrefix("The installer inside Ecran did not answer"))
    }

    // MARK: the file

    @Test func theNewerVersionsFileIsFetchedByItselfAndKeptOnlyWhereItIsItsLine() async {
        let made = Made()
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(made.feed.fetched == ["0.2.1/ecran-0.2.1-macos.dmg"])
        #expect(made.images.names == ["ecran-0.2.1-macos.dmg"] && model.updates.isReady)
        #expect(model.file == "Version 0.2.1 is fetched, and is the file that the project's signed list names.")
        #expect(model.installButton == "Install version 0.2.1 and restart" && model.canInstall)
        #expect(model.foot == "0.2.1 is ready to install" && model.fetchButton == nil)
        // It is not fetched a second time.
        made.later(120)
        await model.tick()
        #expect(made.feed.fetched.count == 1)
    }

    @Test func whatCameAndIsNotTheListsLineIsThrownAwayAndTriedAgainAfterAnHour() async {
        let made = Made()
        made.release("0.2.1", has: false)
        // Of the line's size, and other bytes.
        made.feed.have(Data("an imagE".utf8), as: "ecran-0.2.1-macos.dmg")
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.notFetched == .notTheFile && made.images.names.isEmpty && !model.updates.isReady)
        #expect(model.file == "It could not fetch version 0.2.1: what the update feed gave is not the file that the project's signed list names, and was thrown away. It tries again within the hour.")
        #expect(model.installButton == nil && model.foot == nil)
        // Shorter than its line.
        made.feed.have(Data("an ima".utf8), as: "ecran-0.2.1-macos.dmg")
        #expect(model.fetchButton == "Fetch version 0.2.1")
        await model.fetchNow()
        #expect(model.notFetched == .notTheFile && made.images.names.isEmpty)
        // Longer: the feed's adapter takes no byte more than the line says.
        made.feed.have(Data("an image and more".utf8), as: "ecran-0.2.1-macos.dmg")
        await model.fetchNow()
        #expect(model.notFetched == .notTheFile && made.images.names.isEmpty)
        // By itself it is not tried again before an hour is over.
        made.feed.have(Data("an image".utf8), as: "ecran-0.2.1-macos.dmg")
        let tries = made.feed.fetched.count
        made.later(3599)
        await model.tick()
        #expect(made.feed.fetched.count == tries)
        made.later(1)
        await model.tick()
        #expect(model.updates.isReady && model.notFetched == nil)
    }

    @Test func aFileThatCannotBeKeptOrIsNotThereSaysSo() async {
        let made = Made()
        made.release("0.2.1", has: false)
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.notFetched == .notThere)
        made.feed.have(Data("an image".utf8), as: "ecran-0.2.1-macos.dmg")
        made.images.isFull = true
        await model.fetchNow()
        #expect(model.notFetched == .notKept && made.images.names.isEmpty)
        // A list whose line says more than is fetched: nobody is asked.
        let large = Made()
        let list = String(decoding: aReleaseList("0.2.1"), as: UTF8.self).replacingOccurrences(of: "  8  ecran-0.2.1-macos.dmg", with: "  \(UpdateFeed.fileMost + 1)  ecran-0.2.1-macos.dmg")
        large.feed.give(.answer(large.key.answer(Data(list.utf8))), of: .stable)
        let other = await large.model("0.2.0")
        await other.tick()
        #expect(other.notFetched == .tooLarge && large.feed.fetched.isEmpty)
    }

    @Test func whereThatWasSwitchedOffAFileIsFetchedOnAPressAlone() async {
        let made = Made()
        made.keeping.keep(UpdateChoice(check: .all, channel: .stable, fetches: false, installsAtQuit: true))
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(made.feed.fetched.isEmpty && model.label == "0.2.1 is out" && model.file == nil)
        #expect(model.fetchButton == "Fetch version 0.2.1")
        await model.fetchNow()
        #expect(model.updates.isReady && model.fetchButton == nil)
    }

    @Test func whereTheAppCannotBeReplacedItTellsAndFetchesNothing() async {
        let made = Made()
        made.installer = FakeInstaller(here: .tells)
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        await model.fetchNow()
        #expect(model.label == "0.2.1 is out" && model.news == "Version 0.2.1 is out, of 31 January 2026.")
        #expect(model.byHand?.hasPrefix("It is installed by hand here") == true)
        #expect(made.feed.fetched.isEmpty && made.images.names.isEmpty)
        #expect(model.file == nil && model.installButton == nil && model.fetchButton == nil && model.foot == nil && !model.installsHere)
        #expect(model.atQuit() == nil)
        await model.install()
        #expect(made.installer.asked.isEmpty)
    }

    @Test func aListThatNamesNoImageForAMacTellsAndSaysSo() async {
        let made = Made()
        made.release("0.2.1", image: nil)
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.label == "0.2.1 is out" && made.feed.fetched.isEmpty)
        #expect(model.file == "The list of version 0.2.1 names no image for a Mac: it is installed as this one was.")
        #expect(model.fetchButton == nil && model.installButton == nil)
    }

    // MARK: the choices

    @Test func whatIsChosenIsKeptAndRulesWhatIsAskedAndFetched() async {
        let made = Made()
        made.release("0.2.1")
        made.release("0.3.0-beta.1")
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.updates.isReady)
        // The betas too: the beta's list is asked for once two asks may be.
        var choice = model.choice
        choice.channel = .beta
        await model.choose(choice)
        #expect(made.keeping.choice() == choice && made.feed.asked == [.stable])
        // The file of a version that is told of no longer goes.
        made.later(60)
        await model.tick()
        #expect(made.feed.asked == [.stable, .stable, .beta])
        #expect(model.updates.told?.description == "0.3.0-beta.1" && made.images.names == ["ecran-0.3.0-beta.1-macos.dmg"])
        // Security fixes only: a newer version that mends nothing is not
        // told of, and its file goes.
        choice.check = .security
        await model.choose(choice)
        #expect(model.label == nil && model.news == "No security fix is out for the version this Mac runs." && made.images.names.isEmpty)
        // Off: nobody is asked, and it says what that means.
        choice.check = .off
        await model.choose(choice)
        made.later(48 * 3600)
        let asked = made.feed.asked.count
        await model.tick()
        await model.askNow()
        #expect(made.feed.asked.count == asked && !model.asks && model.hasChoices)
        #expect(model.asking == "Ecran asks nobody whether a newer version is out: you chose to hear of none. It does not hear of a security fix either.")
        // Switched on again, it asks.
        choice.check = .all
        await model.choose(choice)
        #expect(made.feed.asked.count == asked + 2)
        // The next start has what was chosen.
        let again = await made.model("0.2.0")
        #expect(again.choice == choice)
    }

    @Test func fetchingSwitchedOffTakesTheKeptFileAway() async {
        let made = Made()
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.updates.isReady)
        var choice = model.choice
        choice.fetches = false
        await model.choose(choice)
        #expect(!model.updates.isReady && made.images.names.isEmpty && model.fetchButton == "Fetch version 0.2.1")
    }

    @Test func aFaultOfSecurityIsSaidWhateverWasChosenButOff() async {
        let made = Made()
        made.keeping.keep(UpdateChoice(check: .security, channel: .stable, fetches: true, installsAtQuit: true))
        made.release("0.2.2", safe: "0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        #expect(model.isAFault && model.label == "0.2.2 is out, a security fix")
        #expect(model.news == "Version 0.2.0, which this Mac runs, has a fault of security. Version 0.2.2 mends it.")
        // Its file is fetched, and the side bar's foot says the fault.
        #expect(model.updates.isReady && model.foot == "0.2.2 is out, a security fix")
        #expect(made.log.lines.contains("updates: version 0.2.2 is out, a security fix; this one is 0.2.0"))
    }

    // MARK: the install

    @Test func aPressHandsTheInstallerTheListItsSignatureAndTheImageAndTheAppEnds() async throws {
        let made = Made()
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        await model.install()
        let asked = try #require(made.installer.asked.first)
        // The list and its signature as the feed gave them, byte for byte.
        let answer = try #require(made.keeping.answer(of: .stable))
        #expect(asked.list + asked.signature == answer && asked.list == aReleaseList("0.2.1") && asked.opens)
        #expect(model.isInstalling && made.quits == 1 && model.installNote == "Ecran closes now, and opens again as the newer version.")
        // The quit that follows hands nothing over a second time.
        #expect(model.atQuit() == nil)
        await model.install()
        #expect(made.installer.asked.count == 1 && made.quits == 1)
    }

    @Test func nothingIsInstalledUnderAPlay() async {
        let made = Made()
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        made.plays = true
        #expect(!model.canInstall && model.installButton != nil && model.installNote == "It can be installed once what plays is over.")
        await model.install()
        #expect(made.installer.asked.isEmpty && made.quits == 0)
        made.plays = false
        #expect(model.canInstall && model.installNote == "It is installed when Ecran is quit.")
    }

    @Test func whatTheInstallerRefusesIsSaidAndAFileItDoesNotHoldIsFetchedAgain() async {
        let made = Made()
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        made.installer.answers(.not(.notSignedAsThisOne))
        await model.install()
        #expect(made.quits == 0 && !model.isInstalling && model.updates.isReady)
        #expect(model.problem == "Version 0.2.1 was not installed: macOS does not say that the newer Ecran was signed by whoever signed this one.")
        // The image is not the list's, says the installer: it goes.
        made.installer.answers(.not(.notTheImage))
        await model.install()
        #expect(!model.updates.isReady && made.images.names.isEmpty && made.quits == 0)
        // An installer that does not answer.
        await model.fetchNow()
        made.installer.answers(.silent)
        await model.install()
        #expect(model.problem == "Version 0.2.1 was not installed: the installer inside Ecran did not answer.")
    }

    @Test func aQuitHandsTheVersionOverOnceAndTheNextStartSaysThatItStillRunsTheOldOne() async throws {
        let made = Made()
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        let quit = try #require(model.atQuit())
        #expect(quit.handed.list == aReleaseList("0.2.1"))
        // The try is kept before anything is answered.
        let version = try #require(ReleaseVersion("0.2.1"))
        #expect(made.keeping.quit() == QuitInstall(version: version))
        quit.said(.waits)
        #expect(made.keeping.quit() == QuitInstall(version: version, answer: .waits))

        // The app opens again and is still the old one: it says so, and
        // does not try that version at a quit again; the button does.
        let still = await made.model("0.2.0")
        #expect(still.updates.isReady && still.atQuit() == nil)
        #expect(still.problem == "Version 0.2.1 was to be installed when Ecran was quit, and this is still version 0.2.0. It is not tried at a quit again: the button does.")
        #expect(still.installNote == nil && still.canInstall)
        await still.install()
        #expect(made.installer.asked.count == 1 && made.quits == 1)

        // The app that opens as the newer version has nothing to say, and
        // nothing kept of the try or of the file.
        let newer = await made.model("0.2.1")
        #expect(newer.problem == nil && newer.quit == nil && made.keeping.quit() == nil)
        #expect(made.images.names.isEmpty && newer.label == nil)
    }

    @Test func whyAQuitInstalledNothingIsSaidAtTheNextStart() async throws {
        let made = Made()
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        await model.tick()
        try #require(model.atQuit()).said(.not(.notCopied))
        let still = await made.model("0.2.0")
        #expect(still.problem == "Version 0.2.1 was to be installed when Ecran was quit, and this is still version 0.2.0: the newer Ecran could not be copied beside this one. It is not tried at a quit again: the button does.")
    }

    @Test func aQuitInstallsNothingWhereThatWasNotChosenOrNoVersionIsReady() async {
        let made = Made()
        made.keeping.keep(UpdateChoice(check: .all, channel: .stable, fetches: true, installsAtQuit: false))
        made.release("0.2.1")
        let model = await made.model("0.2.0")
        // Nothing is fetched yet.
        #expect(model.atQuit() == nil)
        await model.tick()
        #expect(model.updates.isReady && model.atQuit() == nil && model.installNote == nil)
        #expect(made.keeping.quit() == nil)
    }

    // MARK: the words

    @Test func itSaysItInRomanianToo() async {
        let made = Made()
        made.phrases = .romanian
        made.release("0.2.1")
        let model = await made.model("0.2.0-beta.3")
        #expect(model.standing == "Aceasta este versiunea 0.2.0-beta.3, o versiune beta.")
        await model.tick()
        #expect(model.label == "A apărut 0.2.1" && model.news == "A apărut versiunea 0.2.1, din 31 ianuarie 2026.")
        #expect(model.installButton == "Instalează versiunea 0.2.1 și repornește" && model.foot == "0.2.1 este gata de instalat")
        #expect(model.asking?.hasPrefix("A întrebat fluxul de actualizări la ") == true)
    }

    @Test func whenItAskedIsSaidAsAnHourOfTodayAndADayOfAnother() async {
        let made = Made()
        made.release("0.2.0")
        let model = await made.model("0.2.0")
        await model.tick()
        let hour = Phrasebook.english.hour(made.now)
        #expect(model.asking == "It asked the update feed at \(hour). It asks once a day.")
        let asked = made.now
        made.later(23 * 3600 + 59 * 60)
        if !Calendar.current.isDate(asked, inSameDayAs: made.now) {
            #expect(model.asking == "It asked the update feed on \(Phrasebook.english.dayAndMonth(asked)), at \(hour). It asks once a day.")
        }
    }
}
