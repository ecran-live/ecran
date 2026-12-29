import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct GroupTopShelfTests {
    private let row = TopShelf(heading: "Continue watching", shape: .wide, cards: [
        TopShelfCard(opens: .play(.episode(seriesID: "tt0108778", season: 10, number: 12)), line: "Friends · S10 · E12 · 20 min left",
                     picture: URL(string: "https://images.test/still/friends-10-12"), fraction: 0.26),
        TopShelfCard(opens: .play(.film(titleID: "tt0083658")), line: "Blade Runner · 1 h 47 min left"),
    ])
    private let posters = TopShelf(heading: "Top 10 on Netflix this week", shape: .posters, cards: [
        TopShelfCard(opens: .title(id: "tt4154796", isSeries: false), line: "Avengers: Endgame",
                     picture: URL(string: "https://images.test/poster/tt4154796")),
    ])

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "topshelf-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    private final class Count: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        func add() { lock.withLock { count += 1 } }
        var value: Int { lock.withLock { count } }
    }

    @Test func whatTheAppLeavesIsWhatTheExtensionReads() {
        withDefaults { defaults in
            #expect(GroupTopShelf(defaults: defaults).shelf() == nil)
            #expect(GroupTopShelf(defaults: defaults).leave(row))
            // Another instance: the extension is another process.
            #expect(GroupTopShelf(defaults: defaults).shelf() == row)
            #expect(GroupTopShelf(defaults: defaults).leave(posters))
            #expect(GroupTopShelf(defaults: defaults).shelf() == posters)
        }
    }

    @Test func theSystemIsToldOnlyWhenTheRowDiffers() {
        withDefaults { defaults in
            let told = Count()
            let store = GroupTopShelf(defaults: defaults) { told.add() }
            #expect(store.leave(row) && told.value == 1)
            #expect(!store.leave(row) && told.value == 1)
            #expect(store.leave(.nothing) && told.value == 2)
            #expect(store.shelf() == .nothing)
        }
    }

    @Test func aCardThatOpensNothingTheAppKnowsIsDropped() {
        withDefaults { defaults in
            let written = """
            {"heading":"Continue watching","shape":"wide","cards":[\
            {"opens":"ecran://play/movie/tt0083658","line":"Blade Runner"},\
            {"opens":"https://elsewhere.test/","line":"Not the app's"},\
            {"line":"No address"}]}
            """
            defaults.set(Data(written.utf8), forKey: GroupTopShelf.key)
            let shelf = GroupTopShelf(defaults: defaults).shelf()
            #expect(shelf?.cards == [TopShelfCard(opens: .play(.film(titleID: "tt0083658")), line: "Blade Runner")])
            // Something else under the key: nothing.
            defaults.set("a string", forKey: GroupTopShelf.key)
            #expect(GroupTopShelf(defaults: defaults).shelf() == nil)
        }
    }
}
