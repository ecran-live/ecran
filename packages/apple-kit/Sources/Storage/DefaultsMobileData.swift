import Domain
import Foundation

/// Whether a film is played over mobile data without a question, in the
/// app's preferences, on this device only. One answer for the device:
/// the data it would use is the device's, whoever watches.
public final class DefaultsMobileData: MobileDataStore, @unchecked Sendable {
    static let key = "playOverMobileData"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Asked first, until somebody says otherwise.
    public func plays() -> Bool {
        defaults.bool(forKey: Self.key)
    }

    public func keep(_ plays: Bool) {
        defaults.set(plays, forKey: Self.key)
    }
}
