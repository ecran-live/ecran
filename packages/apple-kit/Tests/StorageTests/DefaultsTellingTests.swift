import Domain
import Foundation
@testable import Storage
import Testing

/// What a device keeps of telling a server a profile's list and what it
/// chose.
@Suite struct DefaultsTellingTests {
    private let t0 = Date(timeIntervalSince1970: 1_897_000_000)

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "telling-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test func whatWasToldOfAListIsThereAtTheNextLaunchAProfileEach() {
        withDefaults { defaults in
            #expect(DefaultsListTelling(defaults: defaults).load() == ListTelling())
            let telling = ListTelling(server: "0a1b2c", mark: "3f9a-42", toldUpTo: t0, takenOff: [
                .init(titleID: "tt0063350", kind: .film, at: t0.addingTimeInterval(-60)), .init(titleID: "tt0108778", kind: .series, at: t0),
            ])
            DefaultsListTelling(defaults: defaults, scope: "3F2A").save(telling)
            #expect(DefaultsListTelling(defaults: defaults, scope: "3F2A").load() == telling)
            #expect(DefaultsListTelling(defaults: defaults).load() == ListTelling())
            DefaultsListTelling(defaults: defaults, scope: "3F2A").forget()
            #expect(DefaultsListTelling(defaults: defaults, scope: "3F2A").load() == ListTelling() && defaults.object(forKey: "listTelling.3F2A") == nil)
            // What was taken off and could not be told is not kept for ever: the newest.
            let many = (0..<DefaultsListTelling.takenOffLimit + 5).map { ListTelling.TakenOff(titleID: "tt\(1_000_000 + $0)", kind: .film, at: t0.addingTimeInterval(Double($0))) }
            DefaultsListTelling(defaults: defaults).save(ListTelling(takenOff: many))
            let kept = DefaultsListTelling(defaults: defaults).load().takenOff
            #expect(kept.count == DefaultsListTelling.takenOffLimit && kept.first?.titleID == "tt1000005" && kept.last == many.last)
            // Anything else under the key is nothing kept.
            defaults.set("not what was told", forKey: DefaultsListTelling.key)
            #expect(DefaultsListTelling(defaults: defaults).load() == ListTelling())
        }
    }

    @Test func whatWasToldOfTheChoicesIsThereAtTheNextLaunchAProfileEach() {
        withDefaults { defaults in
            #expect(DefaultsChoiceTelling(defaults: defaults).load() == ChoiceTelling())
            let telling = ChoiceTelling(server: "0a1b2c", mark: "3f9a-42", subtitles: .init(at: t0, told: true), look: .init(at: t0.addingTimeInterval(-5), told: false),
                                        intros: nil, cleared: .init(at: t0.addingTimeInterval(-600), told: true), tracksToldUpTo: t0.addingTimeInterval(-1))
            DefaultsChoiceTelling(defaults: defaults, scope: "3F2A").save(telling)
            #expect(DefaultsChoiceTelling(defaults: defaults, scope: "3F2A").load() == telling)
            #expect(DefaultsChoiceTelling(defaults: defaults).load() == ChoiceTelling())
            DefaultsChoiceTelling(defaults: defaults, scope: "3F2A").forget()
            #expect(DefaultsChoiceTelling(defaults: defaults, scope: "3F2A").load() == ChoiceTelling() && defaults.object(forKey: "choiceTelling.3F2A") == nil)
            defaults.set(7, forKey: DefaultsChoiceTelling.key)
            #expect(DefaultsChoiceTelling(defaults: defaults).load() == ChoiceTelling())
        }
    }

    /// A profile that is removed takes what was kept of telling its list
    /// and its choices; one that a server knows by another id keeps it.
    @Test func aProfileTakesWhatWasToldAlong() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            let ana = Profile(id: "3F2A", name: "Ana", colour: 1)
            memory.listTelling(of: ana).save(ListTelling(server: "0a1b2c", mark: "1"))
            memory.choiceTelling(of: ana).save(ChoiceTelling(server: "0a1b2c", mark: "2"))
            memory.listTelling(of: .everyone).save(ListTelling(mark: "the-first"))
            #expect(defaults.object(forKey: "listTelling.3F2A") != nil && defaults.object(forKey: "choiceTelling.3F2A") != nil)
            memory.adopt("S1", for: ana)
            let adopted = Profile(id: "S1", name: "Ana", colour: 1)
            #expect(memory.listTelling(of: adopted).load().mark == "1" && memory.choiceTelling(of: adopted).load().mark == "2")
            memory.forget(adopted)
            #expect(memory.listTelling(of: adopted).load() == ListTelling() && memory.choiceTelling(of: adopted).load() == ChoiceTelling())
            #expect(defaults.object(forKey: "listTelling.3F2A") == nil && defaults.object(forKey: "choiceTelling.3F2A") == nil)
            #expect(memory.listTelling(of: .everyone).load().mark == "the-first")
        }
    }
}
