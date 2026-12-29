import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsMyListTests {
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", year: "1994–2004",
                                poster: URL(string: "https://images.test/poster/medium/tt0108778/img"),
                                backdrop: URL(string: "https://images.test/background/medium/tt0108778/img"),
                                logo: URL(string: "https://images.test/logo/medium/tt0108778/img"),
                                overview: "Six friends.", rating: "8.8", genres: ["Comedy"])
    private let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner", year: "1982")

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "mylist-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test func aTitleIsKeptWithItsPicturesAcrossInstances() {
        withDefaults { defaults in
            #expect(DefaultsMyList(defaults: defaults).titles().isEmpty)
            DefaultsMyList(defaults: defaults).add(friends)
            let later = DefaultsMyList(defaults: defaults)
            #expect(later.contains("tt0108778") && !later.contains("tt0083658"))
            let kept = later.titles().first
            #expect(kept?.name == "Friends" && kept?.kind == .series && kept?.year == "1994–2004")
            #expect(kept?.poster == friends.poster && kept?.backdrop == friends.backdrop && kept?.logo == friends.logo)
            #expect(kept?.rating == "8.8" && kept?.genres == ["Comedy"])
            // The one long text is not kept.
            #expect(kept?.overview == nil)
        }
    }

    @Test func theOneAddedLastIsFirstAndOneAddedAgainMovesUp() {
        withDefaults { defaults in
            let list = DefaultsMyList(defaults: defaults)
            list.add(friends)
            list.add(film)
            #expect(list.titles().map(\.id) == ["tt0083658", "tt0108778"])
            list.add(friends)
            #expect(list.titles().map(\.id) == ["tt0108778", "tt0083658"])
        }
    }

    @Test func aTitleTakenOffIsGoneAndAnEmptyListLeavesNothingBehind() {
        withDefaults { defaults in
            let list = DefaultsMyList(defaults: defaults)
            list.add(friends)
            list.add(film)
            list.remove("tt0108778")
            list.remove("tt0000000")
            #expect(list.titles().map(\.id) == ["tt0083658"])
            list.remove("tt0083658")
            #expect(list.titles().isEmpty)
            #expect(defaults.object(forKey: DefaultsMyList.key) == nil)
            list.add(film)
            list.forgetAll()
            #expect(defaults.object(forKey: DefaultsMyList.key) == nil)
        }
    }

    @Test func twoReadersOfOneListDoNotDriftApart() {
        withDefaults { defaults in
            let onATitlesPage = DefaultsMyList(defaults: defaults)
            let onTheHomePage = DefaultsMyList(defaults: defaults)
            onATitlesPage.add(friends)
            #expect(onTheHomePage.contains("tt0108778"))
            onTheHomePage.remove("tt0108778")
            #expect(onATitlesPage.titles().isEmpty)
        }
    }

    @Test func theOneAddedLongestAgoLeavesWhenTheListIsFull() {
        withDefaults { defaults in
            let list = DefaultsMyList(defaults: defaults, limit: 3)
            for number in 1...4 { list.add(Title(id: "tt\(number)", kind: .film, name: "Film \(number)")) }
            #expect(list.titles().map(\.id) == ["tt4", "tt3", "tt2"])
        }
    }

    @Test func somethingElseUnderTheKeyIsAnEmptyListAndABrokenTitleIsDropped() {
        withDefaults { defaults in
            defaults.set("not a list", forKey: DefaultsMyList.key)
            #expect(DefaultsMyList(defaults: defaults).titles().isEmpty)
            defaults.set(Data(#"[{"id":"tt1","series":false,"name":"Kept"},{"name":"No id"},7]"#.utf8), forKey: DefaultsMyList.key)
            #expect(DefaultsMyList(defaults: defaults).titles().map(\.name) == ["Kept"])
        }
    }

    /// A clock a test moves.
    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value = Date(timeIntervalSince1970: 1_897_000_000)
        var now: Date { lock.withLock { value } }
        func advance(_ seconds: TimeInterval) { lock.withLock { value = value.addingTimeInterval(seconds) } }
    }

    /// Each title is kept with when it was put on, and the list's order
    /// is that of its moments: what another device put on stands among
    /// the others by when that was.
    @Test func aTitleIsKeptWithWhenItWasPutOnAndTheListIsInThatOrder() {
        withDefaults { defaults in
            let clock = Clock()
            let t0 = clock.now
            let list = DefaultsMyList(defaults: defaults, now: { clock.now })
            list.add(friends)
            clock.advance(100)
            list.add(film)
            #expect(list.entries() == [ListEntry(title: list.titles()[0], at: t0.addingTimeInterval(100)), ListEntry(title: list.titles()[1], at: t0)])
            // Put on elsewhere between the two, and before both.
            let between = Title(id: "tt0000001", kind: .film, name: "Between"), before = Title(id: "tt0000002", kind: .series, name: "Before")
            list.put(ListEntry(title: between, at: t0.addingTimeInterval(50)))
            list.put(ListEntry(title: before, at: t0.addingTimeInterval(-50)))
            let again = DefaultsMyList(defaults: defaults, now: { clock.now })
            #expect(again.titles().map(\.id) == ["tt0083658", "tt0000001", "tt0108778", "tt0000002"])
            #expect(again.entries().map(\.at) == [100, 50, 0, -50].map { t0.addingTimeInterval($0) })
            // One that is here as late or later stays as it is; a later one moves it.
            list.put(ListEntry(title: Title(id: "tt0108778", kind: .series, name: "An older word"), at: t0.addingTimeInterval(-10)))
            list.put(ListEntry(title: Title(id: "tt0108778", kind: .series, name: "The same moment's"), at: t0))
            #expect(again.entries()[2] == ListEntry(title: again.titles()[2], at: t0) && again.titles()[2].name == "Friends")
            list.put(ListEntry(title: Title(id: "tt0108778", kind: .series, name: "A later word"), at: t0.addingTimeInterval(75)))
            #expect(again.titles().map(\.name) == ["Blade Runner", "A later word", "Between", "Before"])
            // One that is added is the first, whatever the clock did.
            clock.advance(-500)
            list.add(before)
            #expect(again.titles().first?.id == "tt0000002" && again.entries()[0].at > again.entries()[1].at)
        }
    }

    /// The newest are kept by when they were put on, whoever put them on.
    @Test func whatAnotherDevicePutOnLongAgoLeavesFirstWhenTheListIsFull() {
        withDefaults { defaults in
            let clock = Clock()
            let list = DefaultsMyList(defaults: defaults, limit: 3, now: { clock.now })
            for number in 1...3 {
                clock.advance(10)
                list.add(Title(id: "tt\(number)", kind: .film, name: "Film \(number)"))
            }
            list.put(ListEntry(title: Title(id: "tt9", kind: .film, name: "Long ago"), at: clock.now.addingTimeInterval(-3600)))
            #expect(list.titles().map(\.id) == ["tt3", "tt2", "tt1"])
            list.put(ListEntry(title: Title(id: "tt8", kind: .film, name: "A moment ago"), at: clock.now.addingTimeInterval(-5)))
            #expect(list.titles().map(\.id) == ["tt3", "tt8", "tt2"])
        }
    }

    /// A list kept before a title had a moment is given moments the first
    /// time it is read, a second apart in the order it had, once.
    @Test func aListKeptBeforeTitlesHadMomentsIsGivenThemOnce() {
        withDefaults { defaults in
            defaults.set(Data(#"[{"id":"tt3","series":false,"name":"Newest"},{"id":"tt2","series":true,"name":"Middle"},{"id":"tt1","series":false,"name":"Oldest"}]"#.utf8),
                         forKey: DefaultsMyList.key)
            let clock = Clock()
            let t0 = clock.now
            let list = DefaultsMyList(defaults: defaults, now: { clock.now })
            #expect(list.entries().map(\.at) == [0, -1, -2].map { t0.addingTimeInterval($0) })
            #expect(list.titles().map(\.name) == ["Newest", "Middle", "Oldest"] && list.titles()[1].kind == .series)
            // Read again later, by another reader: the same moments.
            clock.advance(3600)
            #expect(DefaultsMyList(defaults: defaults, now: { clock.now }).entries().map(\.at) == [0, -1, -2].map { t0.addingTimeInterval($0) })
            // What an earlier build of the app reads of it is the titles.
            struct Earlier: Decodable { let id: String; let name: String }
            let read = try? JSONDecoder().decode([Earlier].self, from: defaults.data(forKey: DefaultsMyList.key) ?? Data())
            #expect(read?.map(\.id) == ["tt3", "tt2", "tt1"])
        }
    }

    @Test func aScopeKeepsOneListApartFromAnother() {
        withDefaults { defaults in
            DefaultsMyList(defaults: defaults, scope: "3F2A").add(friends)
            #expect(DefaultsMyList(defaults: defaults).titles().isEmpty)
            #expect(defaults.object(forKey: "myList.3F2A") != nil)
        }
    }
}
