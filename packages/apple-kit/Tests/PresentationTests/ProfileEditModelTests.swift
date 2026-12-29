import Domain
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct ProfileEditModelTests {
    private let ana = Profile(id: "a", name: "Ana", colour: 1)

    private func profiles(_ roster: ProfileRoster? = nil, log: RecordingLog = RecordingLog()) -> ProfilesModel {
        let ids = Counter()
        return ProfilesModel(store: MemoryProfileStore(roster), memory: MemoryProfileMemory(), log: log) { "new-\(ids.bump())" }
    }

    @Test func aNewProfileIsThereWithOnePress() {
        let profiles = profiles()
        let model = ProfileEditModel(purpose: .adding, profiles: profiles)
        #expect(model.heading == "New profile")
        #expect(model.picture == "fox" && model.name == "Clever Fox")
        #expect(model.colour == 1)
        #expect(model.canSave)
        #expect(model.save() == Profile(id: "new-1", name: "Clever Fox", colour: 1, picture: "fox"))
        #expect(profiles.profiles.count == 2)
        // Who is watching has not changed.
        #expect(profiles.current == .everyone)
    }

    @Test func anotherPictureBringsItsNameUntilSomebodyChoseOne() {
        let model = ProfileEditModel(purpose: .adding, profiles: profiles())
        model.choose(picture: "owl")
        #expect(model.picture == "owl" && model.name == "Night Owl")
        // A name from the list is theirs: the next picture leaves it.
        model.choose(name: "Captain Couch")
        model.choose(picture: "robot")
        #expect(model.picture == "robot" && model.name == "Captain Couch")
        // So is a typed one; emptied again, the picture names the profile.
        model.type(name: "Bunica")
        model.choose(picture: "cat")
        #expect(model.name == "Bunica")
        model.type(name: " ")
        #expect(!model.canSave)
        model.choose(picture: "dog")
        #expect(model.name == "Top Dog" && model.canSave)
        // The letter is a picture too, and names nobody.
        model.choose(picture: nil)
        #expect(model.picture == nil && model.name == "Top Dog")
    }

    @Test func aNameSomebodyElseHasIsNotOfferedAndNotTakenFromAPicture() {
        let profiles = profiles(ProfileRoster(profiles: [.everyone, Profile(id: "o", name: "Night Owl", colour: 1, picture: "fox")],
                                              currentID: Profile.everyone.id))
        let model = ProfileEditModel(purpose: .adding, profiles: profiles)
        // The fox is taken, the panda is next.
        #expect(model.picture == "panda" && model.name == "Sleepy Panda")
        #expect(!model.names.contains("Night Owl"))
        #expect(model.names.contains("Clever Fox"))
        // The owl may be had twice, but not its name.
        model.choose(picture: "owl")
        #expect(model.picture == "owl" && model.name == "Sleepy Panda")
    }

    @Test func aTypedNameThatWillNotDoIsRefusedInWords() {
        let profiles = profiles(ProfileRoster(profiles: [.everyone, ana], currentID: ana.id))
        let model = ProfileEditModel(purpose: .adding, profiles: profiles)
        model.type(name: "ana")
        #expect(model.save() == nil)
        #expect(model.refusal == "There is already a profile called Ana.")
        #expect(profiles.profiles.count == 2)
        // Another name clears what was said.
        model.choose(name: "Pizza Wizard")
        #expect(model.refusal == nil)
        #expect(model.save()?.name == "Pizza Wizard")
    }

    @Test func aProfileKeepsItsNameWhenItGetsAPicture() {
        let profiles = profiles(ProfileRoster(profiles: [.everyone, ana], currentID: ana.id))
        let model = ProfileEditModel(purpose: .editing(ana), profiles: profiles)
        #expect(model.heading == "Edit Ana")
        #expect(model.picture == nil && model.name == "Ana" && model.colour == 1)
        model.choose(picture: "koala")
        #expect(model.name == "Ana")
        #expect(model.save() == Profile(id: "a", name: "Ana", colour: 1, picture: "koala"))
        #expect(profiles.current.picture == "koala")
        // Its own name stays on offer when it has one of the list's.
        let again = ProfileEditModel(purpose: .editing(profiles.current), profiles: profiles)
        again.choose(name: "Cuddly Koala")
        #expect(again.save()?.name == "Cuddly Koala")
        #expect(ProfileEditModel(purpose: .editing(profiles.current), profiles: profiles).names.contains("Cuddly Koala"))
    }

    @Test func everyNameOnOfferFitsAndNoTwoAreAlike() {
        let names = ProfileAvatars.names
        #expect(names.allSatisfy { !$0.isEmpty && $0.count <= ProfilesModel.longestName })
        #expect(Set(names.map { $0.lowercased() }).count == names.count)
        #expect(Set(ProfileAvatars.all.map(\.id)).count == ProfileAvatars.all.count)
    }
}
