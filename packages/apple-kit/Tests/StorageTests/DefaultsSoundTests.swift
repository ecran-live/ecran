import Domain
import Foundation
import Storage
import Testing

/// The sound's level, kept from one play to the next.
@Suite struct DefaultsSoundTests {
    private func defaults() -> UserDefaults {
        let name = "ecran.tests.sound.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func whereNothingWasSetItIsAsLoudAsTheDevicePlays() {
        #expect(DefaultsSound(defaults: defaults()).sound() == .standard)
    }

    @Test func aLevelAndASilenceAreKept() {
        let kept = defaults()
        DefaultsSound(defaults: kept).keep(Sound(level: 0.35, isMuted: true))
        #expect(DefaultsSound(defaults: kept).sound() == Sound(level: 0.35, isMuted: true))
    }

    @Test func whatIsNoLevelIsReadAsNothingSet() {
        let kept = defaults()
        kept.set(["level": "loud"], forKey: "sound")
        #expect(DefaultsSound(defaults: kept).sound() == .standard)
        kept.set(["level": 7.0], forKey: "sound")
        #expect(DefaultsSound(defaults: kept).sound().level == 1)
    }
}
