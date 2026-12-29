import Domain
import Foundation

/// Whether the connection's numbers are shown, in the app's
/// preferences, on this Apple TV only. One answer for the device: it is
/// about the link and the server, not about who watches.
///
/// A launch argument of the same name (`-connectionDetails 0`) answers
/// for one run, as every argument does, and is never kept.
public final class DefaultsConnectionDetails: ConnectionDetailsStore, @unchecked Sendable {
    static let key = "connectionDetails"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Shown, until somebody turns them off.
    public func shows() -> Bool {
        defaults.object(forKey: Self.key) == nil ? true : defaults.bool(forKey: Self.key)
    }

    public func keep(_ shows: Bool) {
        defaults.set(shows, forKey: Self.key)
    }
}
