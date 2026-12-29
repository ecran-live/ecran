import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsWaitListTests {
    private let ultraman = Title(id: "tt0204714", kind: .film, name: "Ultraman", year: "1967",
                                 poster: URL(string: "https://images.test/poster/medium/tt0204714/img"), overview: "A giant.")
    private let miraculous = Title(id: "tt2580046", kind: .series, name: "Miraculous", year: "2015–")

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "waitlist-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test func aTitleWaitedForIsKeptWithItsPicturesAcrossInstances() {
        withDefaults { defaults in
            #expect(DefaultsWaitList(defaults: defaults).waiting().isEmpty)
            DefaultsWaitList(defaults: defaults).wait(for: ultraman)
            let later = DefaultsWaitList(defaults: defaults)
            #expect(later.isWaiting(for: "tt0204714") && !later.isWaiting(for: "tt2580046"))
            #expect(later.waiting().first?.poster == ultraman.poster && later.waiting().first?.overview == nil)
            #expect(later.arrived().isEmpty)
        }
    }

    @Test func oneThatCameMovesToTheArrivedUntilItWasLookedAt() {
        withDefaults { defaults in
            let list = DefaultsWaitList(defaults: defaults)
            list.wait(for: ultraman)
            list.wait(for: miraculous)
            #expect(list.waiting().map(\.id) == ["tt2580046", "tt0204714"])
            // One that nobody waits for did not come for anybody.
            #expect(list.came(["tt0204714", "tt9999999"]).map(\.id) == ["tt0204714"])
            #expect(list.waiting().map(\.id) == ["tt2580046"])
            #expect(DefaultsWaitList(defaults: defaults).arrived().map(\.id) == ["tt0204714"])
            #expect(list.came(["tt0204714"]).isEmpty)
            list.came(["tt2580046"])
            #expect(list.arrived().map(\.id) == ["tt2580046", "tt0204714"])
            list.seen("tt0204714")
            #expect(list.arrived().map(\.id) == ["tt2580046"] && list.waiting().isEmpty)
            #expect(defaults.object(forKey: "waitingFor") == nil)
        }
    }

    @Test func theAskingCanBeTakenBackAndAskedAgain() {
        withDefaults { defaults in
            let list = DefaultsWaitList(defaults: defaults)
            list.wait(for: ultraman)
            list.stopWaiting(for: "tt0204714")
            #expect(!list.isWaiting(for: "tt0204714") && list.arrived().isEmpty)
            // One that came, and is gone again, can be waited for anew.
            list.wait(for: ultraman)
            list.came(["tt0204714"])
            list.wait(for: ultraman)
            #expect(list.isWaiting(for: "tt0204714") && list.arrived().isEmpty)
            list.forgetAll()
            #expect(list.waiting().isEmpty && list.arrived().isEmpty)
        }
    }

    @Test func eachProfileWaitsForItsOwnAndOnlyTheNewestAreKept() {
        withDefaults { defaults in
            let ana = DefaultsWaitList(defaults: defaults, scope: "3F2A", limit: 2)
            ana.wait(for: ultraman)
            #expect(DefaultsWaitList(defaults: defaults).waiting().isEmpty)
            #expect(defaults.object(forKey: "waitingFor.3F2A") != nil)
            ana.wait(for: miraculous)
            ana.wait(for: Title(id: "tt1000001", kind: .film, name: "Mayday"))
            #expect(ana.waiting().map(\.id) == ["tt1000001", "tt2580046"])
            // Anything else under the key is nothing waited for.
            defaults.set("nonsense", forKey: "waitingFor")
            #expect(DefaultsWaitList(defaults: defaults).waiting().isEmpty)
        }
    }
}
