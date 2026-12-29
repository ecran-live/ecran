import Domain
import Foundation

/// Whether the app asks if anybody is still watching, in the app's
/// preferences, on this Apple TV only. One answer for the device: the
/// question is put to whoever is on the sofa.
///
/// A launch argument of the same name (`-askIfStillWatching 1`) answers
/// for one run, as every argument does, and is never kept.
public final class DefaultsStillWatching: StillWatchingStore, @unchecked Sendable {
    static let key = "askIfStillWatching"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Not asked, until somebody turns it on.
    public func asks() -> Bool {
        defaults.bool(forKey: Self.key)
    }

    public func keep(_ asks: Bool) {
        defaults.set(asks, forKey: Self.key)
    }
}
