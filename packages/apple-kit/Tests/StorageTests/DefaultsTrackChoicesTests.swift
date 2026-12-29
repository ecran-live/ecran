import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsTrackChoicesTests {
    private let romanian = TrackChoice(audio: TrackWish(language: "en", name: "Commentary", channels: 6),
                                       subtitles: .track(TrackWish(language: "ro", isForced: true, isForHardOfHearing: true)))

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "track-choice-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test func aChoiceIsThereAtTheNextLaunchUnderItsTitleOnly() {
        withDefaults { defaults in
            DefaultsTrackChoices(defaults: defaults).keep(romanian, for: "tt0108778")
            let again = DefaultsTrackChoices(defaults: defaults)
            #expect(again.choice(for: "tt0108778") == romanian)
            #expect(again.choice(for: "tt0903747") == nil)
        }
    }

    @Test func subtitlesChosenAwayAreKeptAsThat() {
        withDefaults { defaults in
            DefaultsTrackChoices(defaults: defaults).keep(TrackChoice(subtitles: .off), for: "tt0108778")
            #expect(DefaultsTrackChoices(defaults: defaults).choice(for: "tt0108778") == TrackChoice(subtitles: .off))
        }
    }

    @Test func aNewChoiceReplacesTheOldOne() {
        withDefaults { defaults in
            let choices = DefaultsTrackChoices(defaults: defaults)
            choices.keep(romanian, for: "tt0108778")
            choices.keep(TrackChoice(subtitles: .off), for: "tt0108778")
            #expect(DefaultsTrackChoices(defaults: defaults).choice(for: "tt0108778") == TrackChoice(subtitles: .off))
        }
    }

    @Test func onlyTheNewestTitlesAreKept() {
        withDefaults { defaults in
            let clock = Clock()
            let choices = DefaultsTrackChoices(defaults: defaults, limit: 2) { clock.tick() }
            for id in ["tt1", "tt2", "tt3"] { choices.keep(romanian, for: id) }
            let again = DefaultsTrackChoices(defaults: defaults, limit: 2)
            #expect(again.choice(for: "tt1") == nil)
            #expect(again.choice(for: "tt2") == romanian && again.choice(for: "tt3") == romanian)
        }
    }

    @Test func forgettingLeavesNothing() {
        withDefaults { defaults in
            let choices = DefaultsTrackChoices(defaults: defaults)
            choices.keep(romanian, for: "tt0108778")
            choices.forgetAll()
            #expect(choices.choice(for: "tt0108778") == nil)
            #expect(DefaultsTrackChoices(defaults: defaults).choice(for: "tt0108778") == nil)
        }
    }

    @Test func anythingElseUnderTheKeyIsNothingChosen() {
        withDefaults { defaults in
            defaults.set(Data("not json".utf8), forKey: DefaultsTrackChoices.key)
            #expect(DefaultsTrackChoices(defaults: defaults).choice(for: "tt0108778") == nil)
            defaults.set("a string", forKey: DefaultsTrackChoices.key)
            #expect(DefaultsTrackChoices(defaults: defaults).choice(for: "tt0108778") == nil)
        }
    }

    /// A clock that moves a second at every reading.
    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var seconds = 0.0

        func tick() -> Date {
            lock.withLock {
                seconds += 1
                return Date(timeIntervalSince1970: seconds)
            }
        }
    }

    /// Each choice is kept with when it was made: what another device
    /// chose is taken where it is later, and what its people cleared
    /// elsewhere goes up to that moment and no further.
    @Test func aChoiceIsKeptWithWhenItWasMadeAndTakenOrClearedByThat() {
        withDefaults { defaults in
            let t0 = Date(timeIntervalSince1970: 1_897_000_000)
            let choices = DefaultsTrackChoices(defaults: defaults, now: { t0 })
            choices.keep(romanian, for: "tt0108778")
            #expect(choices.kept() == [KeptTrackChoice(titleID: "tt0108778", choice: romanian, at: t0)])
            let english = TrackChoice(audio: TrackWish(language: "en"))
            choices.take(KeptTrackChoice(titleID: "tt0108778", choice: english, at: t0.addingTimeInterval(-60)))
            choices.take(KeptTrackChoice(titleID: "tt0108778", choice: english, at: t0))
            #expect(choices.choice(for: "tt0108778") == romanian)
            choices.take(KeptTrackChoice(titleID: "tt0108778", choice: english, at: t0.addingTimeInterval(60)))
            choices.take(KeptTrackChoice(titleID: "tt0000001", choice: romanian, at: t0.addingTimeInterval(-600)))
            let again = DefaultsTrackChoices(defaults: defaults)
            #expect(again.choice(for: "tt0108778") == english && again.choice(for: "tt0000001") == romanian)
            #expect(again.kept().sorted { $0.at < $1.at }.map(\.at) == [t0.addingTimeInterval(-600), t0.addingTimeInterval(60)])
            // Cleared elsewhere a moment before the later one was chosen.
            again.forget(upTo: t0.addingTimeInterval(59))
            #expect(DefaultsTrackChoices(defaults: defaults).kept().map(\.titleID) == ["tt0108778"])
            again.forget(upTo: t0.addingTimeInterval(60))
            #expect(DefaultsTrackChoices(defaults: defaults).kept().isEmpty && defaults.object(forKey: DefaultsTrackChoices.key) == nil)
        }
    }

    /// What is taken from another device counts towards the most that is
    /// kept, by when it was chosen.
    @Test func whatIsTakenLeavesTheOldestWhenThereAreTooMany() {
        withDefaults { defaults in
            let t0 = Date(timeIntervalSince1970: 1_897_000_000)
            let choices = DefaultsTrackChoices(defaults: defaults, limit: 2, now: { t0 })
            choices.keep(romanian, for: "tt1")
            choices.take(KeptTrackChoice(titleID: "tt2", choice: romanian, at: t0.addingTimeInterval(-10)))
            choices.take(KeptTrackChoice(titleID: "tt3", choice: romanian, at: t0.addingTimeInterval(-5)))
            #expect(choices.kept().map(\.titleID).sorted() == ["tt1", "tt3"])
        }
    }
}
