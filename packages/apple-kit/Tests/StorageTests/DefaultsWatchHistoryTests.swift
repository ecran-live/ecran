import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsWatchHistoryTests {
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", year: "1994–2004",
                                poster: URL(string: "https://images.test/poster/medium/tt0108778/img"),
                                backdrop: URL(string: "https://images.test/background/medium/tt0108778/img"),
                                overview: "Six friends.", rating: "8.8", genres: ["Comedy"])
    private let film = Playable.film(titleID: "tt8946378")

    private func episode(_ number: Int) -> Episode {
        Episode(seriesID: "tt0108778", season: 10, number: number, name: "Episode \(number)",
                still: URL(string: "https://episodes.test/10/\(number).jpg"))
    }

    private func entry(_ number: Int, position: Double = 612.5, at seconds: Double = 100, watched: Bool = false) -> WatchEntry {
        let episode = episode(number)
        return WatchEntry(playable: episode.playable, title: friends, episode: episode, position: position, duration: 1320,
                          watched: watched, at: Date(timeIntervalSince1970: seconds), release: "Friends.S10.1080p")
    }

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "history-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test func anEntryIsKeptWithWhatItIsAcrossInstances() {
        withDefaults { defaults in
            DefaultsWatchHistory(defaults: defaults).record(entry(1))
            let later = DefaultsWatchHistory(defaults: defaults).entry(of: episode(1).playable)
            #expect(later?.position == 612.5 && later?.duration == 1320)
            #expect(later?.title?.name == "Friends" && later?.title?.kind == .series)
            #expect(later?.title?.backdrop?.absoluteString == "https://images.test/background/medium/tt0108778/img")
            #expect(later?.episode?.name == "Episode 1" && later?.episode?.still != nil)
            #expect(later?.release == "Friends.S10.1080p")
            #expect(later?.resumePosition == 612.5)
            // The one long text is not kept.
            #expect(later?.title?.overview == nil)
            #expect(DefaultsWatchHistory(defaults: defaults).entry(of: film) == nil)
        }
    }

    @Test func entriesComeNewestFirstAndOnePerPlayable() {
        withDefaults { defaults in
            let history = DefaultsWatchHistory(defaults: defaults)
            history.record(entry(1, at: 100))
            history.record(entry(2, at: 200))
            history.record(entry(1, position: 700, at: 300))
            #expect(history.entries().map(\.playable) == [episode(1).playable, episode(2).playable])
            #expect(history.entries().first?.position == 700)
        }
    }

    @Test func aWatchedEntryResumesNowhere() {
        withDefaults { defaults in
            let history = DefaultsWatchHistory(defaults: defaults)
            history.record(entry(1, position: 0, watched: true))
            #expect(history.entry(of: episode(1).playable)?.watched == true)
            #expect(history.entry(of: episode(1).playable)?.resumePosition == nil)
            #expect(history.entry(of: episode(1).playable)?.fraction == 1)
        }
    }

    @Test func forgettingRemovesOneOrAll() {
        withDefaults { defaults in
            let history = DefaultsWatchHistory(defaults: defaults)
            history.record(entry(1, at: 100))
            history.record(entry(2, at: 200))
            history.forget(episode(1).playable)
            #expect(history.entries().map(\.playable) == [episode(2).playable])
            history.forgetAll()
            #expect(DefaultsWatchHistory(defaults: defaults).entries().isEmpty)
        }
    }

    @Test func theOldestAreDroppedPastTheLimit() {
        withDefaults { defaults in
            let history = DefaultsWatchHistory(defaults: defaults, limit: 2)
            history.record(entry(1, at: 100))
            history.record(entry(2, at: 200))
            history.record(entry(3, at: 300))
            #expect(history.entries().map(\.playable) == [episode(3).playable, episode(2).playable])
        }
    }

    @Test func aPositionKeptBeforeThereWasAHistoryStillResumes() {
        withDefaults { defaults in
            defaults.set(["tt0108778:10:1": [183.0, 1_000.0]], forKey: DefaultsWatchHistory.legacyKey)
            let history = DefaultsWatchHistory(defaults: defaults)
            #expect(history.entry(of: episode(1).playable)?.resumePosition == 183)
            // It is listed without a name or a picture: the screen that
            // shows it asks the catalogue what it is.
            #expect(history.entries().map(\.playable) == [episode(1).playable])
            #expect(history.entries().first?.title == nil)
            history.forget(episode(1).playable)
            #expect(history.entry(of: episode(1).playable) == nil)
            #expect(history.entries().isEmpty)
        }
    }

    @Test func anOldPositionGivesWayToARealEntryOfTheSameEpisode() {
        withDefaults { defaults in
            defaults.set(["tt0108778:10:1": [183.0, 1_000.0], "tt8946378": [60.0, 50.0], "not:a:name": [1.0, 1.0], "": [1.0, 1.0]],
                         forKey: DefaultsWatchHistory.legacyKey)
            let history = DefaultsWatchHistory(defaults: defaults)
            history.record(entry(1, position: 700, at: 2_000))
            history.record(entry(2, at: 500))
            // Newest first, the old film's position among them; what is not a name is dropped.
            #expect(history.entries().map(\.playable) == [episode(1).playable, episode(2).playable, film])
            #expect(history.entries().first?.position == 700)
            #expect(history.entry(of: episode(1).playable)?.title?.name == "Friends")
        }
    }

    @Test func somethingElseUnderTheKeyIsReadAsNoHistory() {
        withDefaults { defaults in
            defaults.set("not a history", forKey: DefaultsWatchHistory.key)
            #expect(DefaultsWatchHistory(defaults: defaults).entries().isEmpty)
            defaults.set(Data(#"[{"id":"tt1","position":5,"duration":9,"watched":false,"at":1},{"nonsense":true}]"#.utf8),
                         forKey: DefaultsWatchHistory.key)
            #expect(DefaultsWatchHistory(defaults: defaults).entries().map(\.playable) == [.film(titleID: "tt1")])
        }
    }
}
