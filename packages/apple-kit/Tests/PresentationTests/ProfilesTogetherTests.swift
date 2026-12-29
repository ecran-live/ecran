import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

/// A device's profiles and a server's, brought together: what goes up
/// the first time, what joins, what goes, and what is told later.
@MainActor
@Suite struct ProfilesTogetherTests {
    private let ana = Profile(id: "a", name: "Ana", colour: 1)
    private let dan = Profile(id: "d", name: "Dan", colour: 2)

    private final class Parts {
        let store: MemoryProfileStore
        let memory = MemoryProfileMemory()
        let telling: MemoryProfileTelling
        let log = RecordingLog()
        let ids = Counter()

        init(_ roster: ProfileRoster?, _ telling: ProfileTelling) {
            store = MemoryProfileStore(roster)
            self.telling = MemoryProfileTelling(telling)
        }
    }

    private func parts(_ profiles: [Profile]? = nil, current: String? = nil, told: ProfileTelling = ProfileTelling()) -> Parts {
        let profiles = profiles ?? [.everyone, ana, dan]
        return Parts(ProfileRoster(profiles: profiles, currentID: current ?? profiles[0].id), told)
    }

    private func model(_ parts: Parts) -> ProfilesModel {
        ProfilesModel(store: parts.store, memory: parts.memory, telling: parts.telling, log: parts.log) { [ids = parts.ids] in "new-\(ids.bump())" }
    }

    /// As told to this server before: nothing is untold.
    private func told(_ server: MemoryProfileKeeping) -> ProfileTelling { ProfileTelling(sentTo: server.server, standingOf: server.server) }

    // MARK: the first meeting

    @Test func aServerWithNobodyIsToldThisDevicesOwn() async {
        let parts = parts(current: "a")
        let server = MemoryProfileKeeping()
        let model = model(parts)
        await model.look(at: server)
        #expect(server.has == [.everyone, ana, dan])
        #expect(model.profiles == [.everyone, ana, dan] && model.current == ana)
        #expect(parts.memory.forgotten.isEmpty && parts.memory.adopted.isEmpty)
        #expect(parts.telling.load() == ProfileTelling(sentTo: "a-server", standingOf: "a-server"))
    }

    @Test func whatTheServerHasStandsAndTheSameNameIsTheSamePerson() async {
        let parts = parts(current: "a")
        let home = Profile(id: "everyone", name: "The home", colour: 4, picture: "owl")
        let theirAna = Profile(id: "s1", name: "ANA", colour: 5, picture: "fox")
        let bob = Profile(id: "s2", name: "Bob", colour: 3)
        let server = MemoryProfileKeeping([home, theirAna, bob])
        let model = model(parts)
        await model.look(at: server)
        // The first profile is one on every device: the server's word of it stands. Ana joins the
        // server's Ana, and what this device remembered for her stays with her. Dan is made there.
        #expect(server.has == [home, theirAna, bob, dan])
        #expect(model.profiles == [home, theirAna, bob, dan])
        #expect(model.current == theirAna)
        #expect(parts.memory.adopted == ["a>s1"] && parts.memory.forgotten.isEmpty)
        #expect(parts.store.kept?.currentID == "s1")
        #expect(server.asked == ["list", "keep d", "whose"])
    }

    @Test func aNameThatDiffersInItsMarksAloneIsTheSamePerson() async {
        let parts = parts([.everyone, Profile(id: "a", name: "Stefan", colour: 1)])
        let server = MemoryProfileKeeping([.everyone, Profile(id: "s1", name: "Ștefan", colour: 2)])
        let model = model(parts)
        await model.look(at: server)
        #expect(model.profiles.map(\.id) == ["everyone", "s1"] && parts.memory.adopted == ["a>s1"])
        #expect(server.has.count == 2)
    }

    @Test func whatTheServerHasNoRoomForStaysOnThisDevice() async {
        let parts = parts()
        let theirs = (1...5).map { Profile(id: "s\($0)", name: "Person \($0)", colour: $0 % 6) }
        let server = MemoryProfileKeeping([.everyone] + theirs)
        let model = model(parts)
        await model.look(at: server)
        // Six there already: Ana and Dan are kept here, nothing of theirs is forgotten, and they are untold.
        #expect(server.has.count == 6)
        #expect(model.profiles == [.everyone] + theirs + [ana, dan])
        #expect(parts.memory.forgotten.isEmpty)
        #expect(parts.telling.load() == ProfileTelling(sentTo: "a-server", untoldKept: ["a", "d"], standingOf: "a-server"))
        // Once there is room, they are said.
        server.elsewhere { $0.removeAll { $0.id == "s4" || $0.id == "s5" } }
        await model.look(at: server)
        #expect(Set(server.has.map(\.id)) == ["everyone", "s1", "s2", "s3", "a", "d"])
        #expect(parts.telling.load().untoldKept.isEmpty)
        #expect(parts.memory.forgotten == ["s4", "s5"])
    }

    @Test func whatAServerTakesNoProfileForStaysOnThisDevice() async {
        let odd = Profile(id: "an id/that is none", name: "Odd", colour: 1)
        let parts = parts([.everyone, odd])
        let server = MemoryProfileKeeping()
        let model = model(parts)
        await model.look(at: server)
        #expect(server.has == [.everyone] && server.asked == ["list", "keep everyone", "whose"])
        #expect(model.profiles == [.everyone, odd] && parts.memory.forgotten.isEmpty)
    }

    // MARK: after it

    @Test func aProfileTheServerHasNoLongerGoesHereWithWhatWasRememberedForIt() async {
        let server = MemoryProfileKeeping([.everyone, ana, dan])
        let parts = parts(current: "d", told: told(server))
        let model = model(parts)
        server.elsewhere { $0.removeAll { $0.id == "d" } }
        await model.look(at: server)
        #expect(model.profiles == [.everyone, ana])
        // Whoever was watching is gone: the first of the others is.
        #expect(model.current == .everyone)
        #expect(parts.memory.forgotten == ["d"])
        #expect(parts.log.lines.last == "profiles: 2 as the server has them, Everyone is watching")
    }

    @Test func aProfileMadeOrChangedOnAnotherDeviceIsHereAtTheNextLook() async {
        let server = MemoryProfileKeeping([.everyone, ana, dan])
        let parts = parts(current: "a", told: told(server))
        let model = model(parts)
        let mara = Profile(id: "a", name: "Mara", colour: 1, picture: "cat")
        let new = Profile(id: "s9", name: "Ion", colour: 3)
        server.elsewhere { $0 = [.everyone, mara, self.dan, new] }
        await model.look(at: server)
        #expect(model.profiles == [.everyone, mara, dan, new] && model.current == mara)
        #expect(parts.memory.forgotten.isEmpty && server.asked == ["list"])
    }

    @Test func aLookThatFindsNothingChangedWritesNothing() async {
        let server = MemoryProfileKeeping([.everyone, ana, dan])
        let parts = parts(told: told(server))
        let model = model(parts)
        await model.look(at: server)
        #expect(parts.store.saves == 0 && server.asked == ["list"])
    }

    @Test func aServerThatHasNobodyAnyLongerIsToldThisDevicesOwnAgain() async {
        let server = MemoryProfileKeeping()
        let parts = parts(told: told(server))
        let model = model(parts)
        await model.look(at: server)
        #expect(server.has == [.everyone, ana, dan] && model.profiles.count == 3 && parts.memory.forgotten.isEmpty)
    }

    @Test func anotherServerIsToldThisDevicesOwnAndTakesNothingAway() async {
        let other = MemoryProfileKeeping(server: "another-server", [.everyone])
        let parts = parts(told: ProfileTelling(sentTo: "a-server", untoldRemoved: ["everyone"]))
        let model = model(parts)
        await model.look(at: other)
        // What was removed here was never said to this server: its own first profile is not taken out.
        #expect(other.has == [.everyone, ana, dan] && !other.asked.contains("remove everyone"))
        #expect(parts.memory.forgotten.isEmpty && parts.telling.load() == ProfileTelling(sentTo: "another-server", standingOf: "another-server"))
    }

    // MARK: a change made here

    @Test func aChangeMadeHereIsSoAtOnceAndToldBehindIt() async {
        let server = MemoryProfileKeeping([.everyone, ana, dan])
        let parts = parts(told: told(server))
        let model = model(parts)
        await model.look(at: server)
        #expect(model.add(named: "Ion", picture: "fox") == .done(Profile(id: "new-1", name: "Ion", colour: 3, picture: "fox")))
        #expect(model.profiles.count == 4)
        await model.settled()
        #expect(server.has.last == Profile(id: "new-1", name: "Ion", colour: 3, picture: "fox"))
        model.rename(ana, to: "Mara")
        model.remove(dan)
        await model.settled()
        #expect(server.has == [.everyone, Profile(id: "a", name: "Mara", colour: 1), Profile(id: "new-1", name: "Ion", colour: 3, picture: "fox")])
        #expect(model.profiles == server.has)
        #expect(parts.telling.load() == ProfileTelling(sentTo: "a-server", standingOf: "a-server"))
    }

    @Test func aChangeTheServerCouldNotBeToldIsToldAtTheNextLook() async {
        let server = MemoryProfileKeeping([.everyone, ana, dan])
        let parts = parts(told: told(server))
        let model = model(parts)
        await model.look(at: server)
        server.reachable(false)
        model.add(named: "Ion")
        model.remove(dan)
        await model.settled()
        // Here it is so; there it is not; and what is untold is kept for the next start.
        #expect(model.profiles.map(\.name) == ["Everyone", "Ana", "Ion"])
        #expect(server.has == [.everyone, ana, dan])
        #expect(parts.telling.load() == ProfileTelling(sentTo: "a-server", untoldKept: ["new-1"], untoldRemoved: ["d"], standingOf: "a-server"))
        #expect(parts.log.lines.last == "profiles: the server was not asked who watches: The server cannot be reached.")
        // Another start, the server back: neither does the removed one come back, nor the new one go.
        server.reachable(true)
        let later = self.model(parts)
        await later.look(at: server)
        #expect(server.has.map(\.name) == ["Everyone", "Ana", "Ion"])
        #expect(later.profiles == server.has)
        #expect(parts.telling.load() == ProfileTelling(sentTo: "a-server", standingOf: "a-server"))
        #expect(parts.memory.forgotten == ["d"])
    }

    @Test func aNameAnotherDeviceTookMeanwhileIsTheSamePerson() async {
        let server = MemoryProfileKeeping([.everyone, ana])
        let parts = parts([.everyone, ana], told: told(server))
        let model = model(parts)
        await model.look(at: server)
        server.reachable(false)
        model.add(named: "Ion")
        await model.settled()
        // Another device made an Ion meanwhile.
        let theirs = Profile(id: "s7", name: "Ion", colour: 4, picture: "owl")
        server.elsewhere { $0.append(theirs) }
        server.reachable(true)
        await model.look(at: server)
        #expect(model.profiles == [.everyone, ana, theirs] && server.has == [.everyone, ana, theirs])
        #expect(parts.memory.adopted == ["new-1>s7"] && parts.memory.forgotten.isEmpty)
    }

    @Test func aLookTakesNothingOverAChangeMadeWhileItAsked() async {
        let server = MemoryProfileKeeping([.everyone, ana, dan])
        let parts = parts(told: told(server))
        let model = model(parts)
        server.whileAsked { await MainActor.run { _ = model.add(named: "Ion") } }
        await model.look(at: server)
        await model.settled()
        // The list was read before Ion was made: taken as it was, it would have removed him.
        #expect(model.profiles.map(\.name) == ["Everyone", "Ana", "Dan", "Ion"])
        #expect(server.has.map(\.name) == ["Everyone", "Ana", "Dan", "Ion"])
        #expect(parts.memory.forgotten.isEmpty)
    }

    // MARK: a guest's device

    @Test func aGuestIsToldOnceWhatTheServerKeepsOfThem() async {
        let server = MemoryProfileKeeping(ofAGuest: true)
        let parts = parts([.everyone])
        let model = model(parts)
        #expect(!model.tellsAGuest && !model.isAGuests)
        await model.look(at: server)
        #expect(model.tellsAGuest && model.isAGuests)
        // Until it was read it is said at every start; the server is asked whose the device is once.
        let again = self.model(parts)
        // Whose the device is, is known at the next start before the server answers: what is the owner's alone is not offered meanwhile.
        #expect(again.isAGuests)
        await again.look(at: server)
        #expect(again.tellsAGuest && server.asked.filter { $0 == "whose" }.count == 1)
        again.guestWasTold()
        #expect(!again.tellsAGuest)
        let later = self.model(parts)
        await later.look(at: server)
        #expect(!later.tellsAGuest)
        #expect(parts.telling.load() == ProfileTelling(sentTo: "a-server", standingOf: "a-server", isAGuests: true, guestWasTold: true))
        // Another server's guest is told of that one.
        let other = MemoryProfileKeeping(server: "another-server", ofAGuest: true)
        await later.look(at: other)
        #expect(later.tellsAGuest)
    }

    @Test func aDeviceOfTheHomesOwnIsToldNothing() async {
        let server = MemoryProfileKeeping()
        let parts = parts([.everyone])
        let model = model(parts)
        await model.look(at: server)
        #expect(!model.tellsAGuest && !model.isAGuests && parts.telling.load().standingOf == "a-server")
        model.guestWasTold()
        #expect(parts.telling.load().guestWasTold == false)
    }

    // MARK: no server that keeps any

    @Test func whereNoServerKeepsProfilesThisDeviceHasItsOwn() async {
        let parts = parts()
        let model = model(parts)
        await model.look(at: nil)
        model.add(named: "Ion")
        model.remove(dan)
        await model.settled()
        #expect(model.profiles.map(\.name) == ["Everyone", "Ana", "Ion"] && parts.memory.forgotten == ["d"])
    }

    // MARK: a name

    @Test func aNameIsKeptAsAServerTakesIt() {
        #expect(Profile.name(from: "  Ana \t Maria\u{200B} ") == "Ana Maria")
        #expect(Profile.isAName("Ana 👨‍👩‍👧") && Profile.name(from: "Ana 👨‍👩‍👧") == "Ana 👨‍👩‍👧")
        #expect(!Profile.isAName("") && !Profile.isAName(" Ana") && !Profile.isAName("Ana\u{200B}") && !Profile.isAName(String(repeating: "a", count: 21)))
        // Twenty as a person counts them may be more than a server takes.
        #expect(!Profile.isAName(String(repeating: "👨‍👩‍👧", count: 9)))
        let parts = parts([.everyone])
        let model = model(parts)
        #expect(model.add(named: String(repeating: "👨‍👩‍👧", count: 9)) == .refused("A name can be 20 letters long at most."))
        #expect(model.add(named: "Io\u{200B}n") == .done(Profile(id: "new-1", name: "Ion", colour: 1)))
    }
}
