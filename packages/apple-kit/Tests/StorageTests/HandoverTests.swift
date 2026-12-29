import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct HandoverTests {
    /// Credentials in memory: the package's tests have no Keychain.
    private final class Shelf: SecretShelf, @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String: [String: Data]]
        private let refuses: Set<String>

        init(_ kept: [String: [String: Data]] = [:], refuses: Set<String> = []) {
            self.kept = kept
            self.refuses = refuses
        }

        func all(service: String) -> [String: Data] { lock.withLock { kept[service] ?? [:] } }

        func keep(_ secret: Data, service: String, name: String) -> Bool {
            guard !refuses.contains(name) else { return false }
            lock.withLock { kept[service, default: [:]][name] = secret }
            return true
        }
    }

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        withNamedDefaults { defaults, _ in body(defaults) }
    }

    /// The same, with the name they are kept under.
    private func withNamedDefaults(_ body: (UserDefaults, String) -> Void) {
        let suite = "handover-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults, suite)
    }

    /// This app's keeping, over the test's preferences.
    private func keeping(_ defaults: UserDefaults, _ shelf: Shelf, domain: String = "") -> DefaultsHandoverKeep {
        DefaultsHandoverKeep(defaults: defaults, domain: domain, service: own, secrets: shelf)
    }

    private let before = "com.example.before"
    private let own = "com.example.app"
    private let secrets = ["server": Data("a made-up credential".utf8), "sharing.7F3A": Data("{}".utf8)]

    /// What the app before leaves: its preferences as one property list.
    private func copy(of preferences: [String: Any]) -> Data {
        try! PropertyListSerialization.data(fromPropertyList: preferences, format: .binary, options: 0)
    }

    private var preferences: [String: Any] {
        ["profiles": Data("who watches".utf8), "watchHistory.7F3A": [["id": "tt0083658", "at": 1200.5]], "matchTheTV": true, "appLanguage": "ro"]
    }

    @Test func whatWasLeftIsThePreferencesAndTheCredentialsOfTheAppBefore() {
        withDefaults { group in
            let shelf = Shelf([before: secrets, own: ["server": Data("another".utf8)]])
            let source = GroupHandover(defaults: group, service: before, secrets: shelf)
            #expect(source.left() == nil)
            // One copy: a dictionary is not written twice in the same order.
            let copy = copy(of: preferences)
            group.set(copy, forKey: "handover")
            #expect(source.left() == Handover(preferences: copy, secrets: secrets))
        }
    }

    @Test func credentialsAloneAreNoHandover() {
        withDefaults { group in
            #expect(GroupHandover(defaults: group, service: before, secrets: Shelf([before: secrets])).left() == nil)
        }
    }

    @Test func aBuildWithoutTheGroupSeesNothingLeft() {
        let source = GroupHandover(defaults: nil, service: before, secrets: Shelf([before: secrets]))
        #expect(source.left() == nil)
        source.remove()
    }

    @Test func removingLeavesWordAndTakesNoCredentialAway() {
        withDefaults { group in
            let shelf = Shelf([before: secrets])
            let source = GroupHandover(defaults: group, service: before, secrets: shelf)
            group.set(copy(of: preferences), forKey: "handover")
            source.remove()
            #expect(source.left() == nil)
            #expect(group.object(forKey: "handover") == nil)
            #expect(group.bool(forKey: "handoverTaken"))
            // The app before goes on working.
            #expect(shelf.all(service: before) == secrets)
        }
    }

    @Test func takingMakesEveryPreferenceAndCredentialThisAppsOwn() {
        withDefaults { defaults in
            let shelf = Shelf([before: secrets])
            let keep = keeping(defaults, shelf)
            #expect(!keep.taken)
            let count = keep.take(Handover(preferences: copy(of: preferences), secrets: secrets))
            #expect(count == HandoverCount(preferences: 4, secrets: 2))
            #expect(keep.taken)
            #expect(defaults.data(forKey: "profiles") == Data("who watches".utf8))
            #expect(defaults.bool(forKey: "matchTheTV"))
            #expect(defaults.string(forKey: "appLanguage") == "ro")
            let history = defaults.array(forKey: "watchHistory.7F3A") as? [[String: Any]]
            #expect(history?.first?["id"] as? String == "tt0083658")
            #expect(history?.first?["at"] as? Double == 1200.5)
            #expect(shelf.all(service: own) == secrets)
            #expect(shelf.all(service: before) == secrets)
            // Another instance: the next start is another process.
            #expect(keeping(defaults, shelf).taken)
        }
    }

    @Test func anAppHoldsNothingUntilItKeepsAPreference() {
        withNamedDefaults { defaults, suite in
            let keep = keeping(defaults, Shelf([own: secrets]), domain: suite)
            #expect(keep.holdsNothing)
            #expect(keep.take(Handover(preferences: copy(of: preferences), secrets: [:])) != nil)
            #expect(!keep.holdsNothing)
        }
    }

    @Test func aCredentialThisAppAlreadyHasIsLeftAsItIs() {
        withDefaults { defaults in
            let mine = Data("https://another.test/e1.token".utf8)
            let shelf = Shelf([own: ["server": mine]])
            #expect(keeping(defaults, shelf).take(Handover(preferences: copy(of: preferences), secrets: secrets)) == HandoverCount(preferences: 4, secrets: 2))
            #expect(shelf.all(service: own) == ["server": mine, "sharing.7F3A": secrets["sharing.7F3A"]!])
        }
    }

    @Test func aCredentialTheKeychainRefusesIsNotCounted() {
        withDefaults { defaults in
            let shelf = Shelf(refuses: ["sharing.7F3A"])
            let keep = keeping(defaults, shelf)
            #expect(keep.take(Handover(preferences: copy(of: preferences), secrets: secrets)) == HandoverCount(preferences: 4, secrets: 1))
            #expect(shelf.all(service: own) == ["server": secrets["server"]!])
        }
    }

    @Test func whatIsNoListOfPreferencesIsNotTaken() {
        withDefaults { defaults in
            let shelf = Shelf()
            let keep = keeping(defaults, shelf)
            #expect(keep.take(Handover(preferences: Data("not a property list".utf8), secrets: secrets)) == nil)
            let list = try! PropertyListSerialization.data(fromPropertyList: ["a", "b"], format: .binary, options: 0)
            #expect(keep.take(Handover(preferences: list, secrets: secrets)) == nil)
            #expect(!keep.taken)
            #expect(shelf.all(service: own).isEmpty)
        }
    }
}
