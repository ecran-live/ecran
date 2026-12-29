import Domain
import Foundation

/// How loud the app plays, in the app's preferences, on this device
/// only: one for the app, whoever watches.
public final class DefaultsSound: SoundStore, @unchecked Sendable {
    static let key = "sound"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Anything else under the key is read as nothing set.
    public func sound() -> Sound {
        guard let kept = defaults.dictionary(forKey: Self.key), let level = kept["level"] as? Double else { return .standard }
        return Sound(level: level, isMuted: kept["muted"] as? Bool ?? false)
    }

    public func keep(_ sound: Sound) {
        defaults.set(["level": sound.level, "muted": sound.isMuted], forKey: Self.key)
    }
}
