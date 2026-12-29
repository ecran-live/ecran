import Domain
import Foundation

/// Whether somebody has intros gone past by themselves, in the app's
/// preferences, on this Apple TV only. `scope` keeps one profile's
/// apart from another's; nil is the first profile's.
///
/// A launch argument of the same name (`-introSkipping 1`) answers for
/// one run for the first profile, as every argument does, and is never
/// kept.
public final class DefaultsIntroSkipping: IntroSkippingStore, @unchecked Sendable {
    static let key = "introSkipping"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, scope: String? = nil) {
        self.defaults = defaults
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
    }

    /// Not by itself, until somebody turns it on.
    public func skipsByItself() -> Bool {
        defaults.bool(forKey: key)
    }

    public func keep(_ skipsByItself: Bool) {
        defaults.set(skipsByItself, forKey: key)
    }

    public func forget() {
        defaults.removeObject(forKey: key)
    }
}
