import Domain
import Foundation
@testable import Storage
import Testing

/// What a profile keeps of the history it shares.
@Suite struct ProfileSharingKeepTests {
    private let ana = Profile(id: "3F2A", name: "Ana", colour: 1)
    private let account = SharingAccount(pass: SharingPass(access: "a", renewal: "r", expires: Date(timeIntervalSince1970: 2000)), name: "sofa")

    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "sharing-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test func theMarksAndWhatIsUntoldComeBackAsTheyWereAndAProfilesAreItsOwn() {
        withDefaults { defaults in
            let everyone = ProfileSharingKeep(defaults: defaults)
            let hers = ProfileSharingKeep(defaults: defaults, scope: ana.id)
            #expect(everyone.marks() == SharingMarks() && everyone.untold().isEmpty)
            let marks = SharingMarks(finished: Date(timeIntervalSince1970: 100), left: nil)
            let untold = [UntoldFinish(playable: .film(titleID: "tt2395427"), at: Date(timeIntervalSince1970: 50)),
                          UntoldFinish(playable: .episode(seriesID: "tt0108778", season: 10, number: 1), at: Date(timeIntervalSince1970: 60))]
            everyone.keep(marks)
            everyone.keep(untold: untold)
            #expect(ProfileSharingKeep(defaults: defaults).marks() == marks)
            #expect(ProfileSharingKeep(defaults: defaults).untold() == untold)
            #expect(hers.marks() == SharingMarks() && hers.untold().isEmpty)
            everyone.keep(untold: [])
            #expect(defaults.object(forKey: ProfileSharingKeep.untoldKey) == nil)
        }
    }

    @Test func noMoreThanAHundredUntoldPlaysAreKeptTheNewest() {
        withDefaults { defaults in
            let keep = ProfileSharingKeep(defaults: defaults)
            keep.keep(untold: (1...130).map { UntoldFinish(playable: .film(titleID: "tt\($0)"), at: Date(timeIntervalSince1970: Double($0))) })
            #expect(keep.untold().count == 100)
            #expect(keep.untold().first?.playable == .film(titleID: "tt31"))
        }
    }

    @Test func forgettingAProfileForgetsItsAccountAndItsMarks() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            memory.sharing(of: ana).keep(account)
            memory.sharing(of: ana).keep(SharingMarks(finished: Date(timeIntervalSince1970: 100)))
            memory.sharing(of: .everyone).keep(account)
            #expect(memory.sharing(of: ana).account() == account)
            memory.forget(ana)
            #expect(memory.sharing(of: ana).account() == nil)
            #expect(memory.sharing(of: ana).marks() == SharingMarks())
            #expect(memory.sharing(of: .everyone).account() == account, "another profile's stays")
        }
    }
}
