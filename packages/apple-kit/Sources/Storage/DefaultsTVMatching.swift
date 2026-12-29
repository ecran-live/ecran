import Domain
import Foundation

/// Whether the app asks the TV set to follow each file's frame rate,
/// in the app's preferences, on this Apple TV only. One answer for the
/// device: it is about the set, not about who watches.
///
/// A launch argument of the same name (`-matchTheTV 1`) answers for one
/// run, as every argument does, and is never kept.
public final class DefaultsTVMatching: TVMatchingStore, @unchecked Sendable {
    static let key = "matchTheTV"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Not asked, until somebody turns it on.
    public func matches() -> Bool {
        defaults.bool(forKey: Self.key)
    }

    public func keep(_ matches: Bool) {
        defaults.set(matches, forKey: Self.key)
    }
}
