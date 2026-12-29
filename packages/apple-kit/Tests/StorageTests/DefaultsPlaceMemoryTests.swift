import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsPlaceMemoryTests {
    private let film = FilePlaces(size: 17_255_239_608, index: 17_255_043_547,
                                  left: .init(seconds: 3457, byte: 7_008_600_000), duration: 8478.784)

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "place-memory-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test func whereAFileWasReadIsThereAtTheNextLaunchUnderThatFileOnly() {
        withDefaults { defaults in
            DefaultsPlaceMemory(defaults: defaults).remember(film, of: "tt2395427 | Ultron.1080p")
            let again = DefaultsPlaceMemory(defaults: defaults)
            #expect(again.places(of: "tt2395427 | Ultron.1080p") == film)
            #expect(again.places(of: "tt2395427 | Ultron.2160p") == nil)
            // A later play left somewhere else takes its place; one with no index and no place is kept as that.
            var later = film
            later.left = .init(seconds: 5000, byte: 10_100_000_000)
            again.remember(later, of: "tt2395427 | Ultron.1080p")
            again.remember(FilePlaces(size: 1000), of: "bare")
            let third = DefaultsPlaceMemory(defaults: defaults)
            #expect(third.places(of: "tt2395427 | Ultron.1080p") == later)
            #expect(third.places(of: "bare") == FilePlaces(size: 1000))
        }
    }

    @Test func onlyTheNewestFilesAreKeptAndAnythingElseUnderTheKeyIsNothing() {
        withDefaults { defaults in
            let clock = Clock()
            let memory = DefaultsPlaceMemory(defaults: defaults, limit: 2) { clock.tick() }
            memory.remember(film, of: "one")
            memory.remember(film, of: "two")
            memory.remember(film, of: "three")
            let again = DefaultsPlaceMemory(defaults: defaults, limit: 2)
            #expect(again.places(of: "one") == nil)
            #expect(again.places(of: "two") == film && again.places(of: "three") == film)
            defaults.set("not what is kept there", forKey: DefaultsPlaceMemory.key)
            #expect(DefaultsPlaceMemory(defaults: defaults).places(of: "two") == nil)
        }
    }

    /// A clock that is a second later at every look.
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
}
