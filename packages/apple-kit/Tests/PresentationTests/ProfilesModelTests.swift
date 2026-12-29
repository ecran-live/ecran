import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct ProfilesModelTests {
    private let ana = Profile(id: "a", name: "Ana", colour: 1)
    private let dan = Profile(id: "d", name: "Dan", colour: 2)

    private func model(_ roster: ProfileRoster? = nil, store: MemoryProfileStore? = nil,
                       memory: MemoryProfileMemory = MemoryProfileMemory(), log: RecordingLog = RecordingLog()) -> ProfilesModel {
        let ids = Counter()
        return ProfilesModel(store: store ?? MemoryProfileStore(roster), memory: memory, log: log) { "new-\(ids.bump())" }
    }

    private var three: ProfileRoster {
        ProfileRoster(profiles: [.everyone, ana, dan], currentID: ana.id)
    }

    // MARK: who is watching

    @Test func aFreshAppleTVHasOneProfileAndNobodyToTellApart() {
        let store = MemoryProfileStore()
        let model = model(store: store)
        #expect(model.profiles == [.everyone])
        #expect(model.current == .everyone)
        #expect(model.viewerName == nil && model.viewer == nil)
        // Nothing is written until something changes.
        #expect(store.saves == 0)
    }

    @Test func withMoreThanOneItGoesOnAsWhoWatchedLast() {
        let store = MemoryProfileStore(three)
        let log = RecordingLog()
        let model = model(store: store, log: log)
        #expect(model.current == ana)
        #expect(model.viewerName == "Ana" && model.viewer == model.current)
        #expect(log.lines == ["profiles: 3, going on as Ana, who watched last"])
        #expect(store.saves == 0)
    }

    @Test func aChoiceIsKeptForTheNextStart() {
        let store = MemoryProfileStore(three)
        let log = RecordingLog()
        let model = model(store: store, log: log)
        model.choose(dan)
        #expect(model.current == dan)
        #expect(self.model(store: store).current == dan)
        #expect(store.kept?.currentID == dan.id)
        #expect(log.lines.last == "profiles: Dan is watching")
    }

    @Test func choosingWhoWatchedLastWritesNothing() {
        let store = MemoryProfileStore(three)
        let model = model(store: store)
        model.choose(ana)
        #expect(store.saves == 0)
    }

    @Test func aProfileThatIsNotOfThisAppleTVIsNotChosen() {
        let model = model(three)
        model.choose(Profile(id: "x", name: "Nobody", colour: 0))
        #expect(model.current == ana)
    }

    @Test func aLaunchWithoutARemoteNamesTheProfileOrGoesOn() {
        let model = model(three)
        #expect(!model.choose(named: "Maria"))
        #expect(model.current == ana)
        #expect(model.choose(named: " dan "))
        #expect(model.current == dan)
    }

    @Test func aRosterWhoseLastViewerIsGoneStartsWithTheFirst() {
        let model = model(ProfileRoster(profiles: [ana, dan], currentID: "gone"))
        #expect(model.current == ana)
    }

    // MARK: each has a memory of its own

    @Test func theHistoryTheListAndTheChoicesAreTheCurrentProfilesOwn() {
        let memory = MemoryProfileMemory()
        let model = model(three, memory: memory)
        let film = Playable.film(titleID: "tt0083658")
        model.history.record(WatchEntry(playable: film, position: 600, duration: 7000, at: Date(timeIntervalSince1970: 10)))
        model.myList.add(Title(id: "tt0083658", kind: .film, name: "Blade Runner"))
        model.trackChoices.keep(TrackChoice(subtitles: .off), for: "tt0083658")
        model.choose(dan)
        #expect(model.history.entries().isEmpty)
        #expect(model.myList.titles().isEmpty)
        #expect(model.trackChoices.choice(for: "tt0083658") == nil)
        model.choose(ana)
        #expect(model.history.entry(of: film)?.position == 600)
        #expect(model.myList.contains("tt0083658"))
        #expect(model.trackChoices.choice(for: "tt0083658") == TrackChoice(subtitles: .off))
    }

    // MARK: adding

    @Test func aNewProfileIsKeptWithAColourNobodyHasAndDoesNotTakeOver() {
        let store = MemoryProfileStore()
        let model = model(store: store)
        #expect(model.add(named: "  Ana   Maria ") == .done(Profile(id: "new-1", name: "Ana Maria", colour: 1)))
        #expect(model.profiles.map(\.name) == ["Everyone", "Ana Maria"])
        #expect(model.current == .everyone)
        #expect(model.viewerName == "Everyone")
        #expect(store.kept?.profiles.count == 2)
        // The next start goes on as the one who added it, too.
        #expect(self.model(store: store).current == .everyone)
    }

    @Test func aNameIsNeededAndCannotBeTakenTwice() {
        let model = model(three)
        #expect(model.add(named: "   ") == .refused("A profile needs a name."))
        #expect(model.add(named: "ANA") == .refused("There is already a profile called Ana."))
        #expect(model.add(named: String(repeating: "a", count: 21)) == .refused("A name can be 20 letters long at most."))
        #expect(model.profiles.count == 3)
    }

    @Test func anAppleTVHoldsSixProfiles() {
        let model = model()
        for name in ["A", "B", "C", "D", "E"] { model.add(named: name) }
        #expect(model.profiles.count == 6 && !model.canAdd)
        #expect(Set(model.profiles.map(\.colour)).count == 6)
        #expect(model.add(named: "F") == .refused("This Apple TV holds 6 profiles at most."))
    }

    // MARK: renaming

    @Test func aProfileCanBeRenamedAlsoTheOneWatching() {
        let store = MemoryProfileStore(three)
        let model = model(store: store)
        #expect(model.rename(ana, to: "Anca") == .done(Profile(id: "a", name: "Anca", colour: 1)))
        #expect(model.current.name == "Anca")
        #expect(store.kept?.profiles[1].name == "Anca")
        // Its own name in another case is no clash; another's is.
        #expect(model.rename(model.current, to: "ANCA") == .done(Profile(id: "a", name: "ANCA", colour: 1)))
        #expect(model.rename(model.current, to: "dan") == .refused("There is already a profile called Dan."))
    }

    // MARK: removing

    @Test func aRemovedProfileTakesItsMemoryWithIt() {
        let memory = MemoryProfileMemory()
        let store = MemoryProfileStore(three)
        let model = model(store: store, memory: memory)
        model.choose(ana)
        model.remove(dan)
        #expect(model.profiles == [.everyone, ana])
        #expect(memory.forgotten == ["d"])
        #expect(model.current == ana)
        #expect(store.kept?.profiles.map(\.id) == ["everyone", "a"])
    }

    @Test func removingTheOneWatchingHandsOverToTheFirst() {
        let model = model(three)
        model.choose(ana)
        model.remove(ana)
        #expect(model.current == .everyone)
        #expect(model.viewerName == "Everyone")
    }

    @Test func theLastProfileStaysAndThenThereIsNobodyToTellApart() {
        let memory = MemoryProfileMemory()
        let model = model(ProfileRoster(profiles: [ana, dan], currentID: dan.id), memory: memory)
        #expect(model.viewerName == "Dan")
        model.remove(dan)
        #expect(model.viewerName == nil)
        #expect(!model.canRemove(ana))
        model.remove(ana)
        #expect(model.profiles == [ana])
        #expect(memory.forgotten == ["d"])
    }

    // MARK: pictures and names

    @Test func aNewProfileIsOfferedAPictureAndItsNameThatNobodyHas() {
        let model = model()
        #expect(model.proposal().picture == "fox")
        #expect(model.proposal().name == "Clever Fox")
        model.add(named: "Clever Fox", picture: "fox")
        // The next one is offered the next picture, and no taken name.
        #expect(model.proposal().picture == "panda")
        #expect(model.proposal().name == "Sleepy Panda")
        #expect(!model.names(besides: nil).contains("Clever Fox"))
        #expect(model.names(besides: model.profiles[1]).contains("Clever Fox"))
        // Somebody typed the panda's name for themselves: the panda is
        // passed over, since its name is gone.
        model.add(named: "sleepy panda")
        #expect(model.proposal().picture == "owl")
        #expect(model.proposal().name == "Night Owl")
    }

    @Test func aPictureIsKeptWithTheProfileAndAnUnknownOneIsALetter() {
        let store = MemoryProfileStore()
        let log = RecordingLog()
        let model = model(store: store, log: log)
        #expect(model.add(named: "Ana", picture: "owl") == .done(Profile(id: "new-1", name: "Ana", colour: 1, picture: "owl")))
        #expect(log.lines.last == "profiles: Ana was added with the owl, 2 now")
        #expect(store.kept?.profiles.last?.picture == "owl")
        #expect(self.model(store: store).profiles.last?.picture == "owl")
        if case .done(let dan) = model.add(named: "Dan", picture: "a picture of a later build") {
            #expect(dan.picture == nil)
        } else {
            Issue.record("Dan was not added")
        }
    }

    @Test func aProfileCanBeGivenAnotherPictureAndAnotherNameAtOnce() {
        let store = MemoryProfileStore(three)
        let log = RecordingLog()
        let model = model(store: store, log: log)
        #expect(model.change(ana, name: "Night Owl", picture: "owl") == .done(Profile(id: "a", name: "Night Owl", colour: 1, picture: "owl")))
        #expect(model.current.name == "Night Owl" && model.current.picture == "owl")
        #expect(log.lines.suffix(2) == ["profiles: Ana is now called Night Owl", "profiles: Night Owl has the owl for a picture"])
        // A rename keeps the picture; back to the letter is a change too.
        model.rename(model.current, to: "Ana")
        #expect(model.current.picture == "owl")
        model.change(model.current, name: "Ana", picture: nil)
        #expect(model.current.picture == nil)
        #expect(log.lines.last == "profiles: Ana has a letter for a picture")
        // Nothing changed, nothing written.
        let saves = store.saves
        model.change(model.current, name: "Ana", picture: nil)
        #expect(store.saves == saves)
        #expect(model.change(dan, name: "ana", picture: nil) == .refused("There is already a profile called Ana."))
    }
}
