import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsPictureMemoryTests {
    private let film = RememberedPicture(framesPerSecond: 24000.0 / 1001, release: "Blade.Runner.1982.1080p")

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "picture-memory-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test func whatAFileWasIsThereAtTheNextLaunchUnderItsTitleOnly() {
        withDefaults { defaults in
            DefaultsPictureMemory(defaults: defaults).remember(film, of: "tt0083658")
            let again = DefaultsPictureMemory(defaults: defaults)
            #expect(again.picture(of: "tt0083658") == film)
            #expect(again.picture(of: "tt0108778") == nil)
            // A later play of another release takes its place.
            let pal = RememberedPicture(framesPerSecond: 25, release: nil)
            again.remember(pal, of: "tt0083658")
            #expect(DefaultsPictureMemory(defaults: defaults).picture(of: "tt0083658") == pal)
        }
    }

    @Test func onlyTheNewestTitlesAreKeptAndAnythingElseUnderTheKeyIsNothing() {
        withDefaults { defaults in
            let clock = Clock()
            let memory = DefaultsPictureMemory(defaults: defaults, limit: 2) { clock.tick() }
            for id in ["tt1", "tt2", "tt3"] { memory.remember(film, of: id) }
            #expect(memory.picture(of: "tt1") == nil && memory.picture(of: "tt2") == film && memory.picture(of: "tt3") == film)
            defaults.set("not what was written", forKey: DefaultsPictureMemory.key)
            #expect(DefaultsPictureMemory(defaults: defaults).picture(of: "tt3") == nil)
        }
    }

    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var seconds = 1_000_000.0
        func tick() -> Date {
            lock.withLock {
                seconds += 1
                return Date(timeIntervalSince1970: seconds)
            }
        }
    }
}
