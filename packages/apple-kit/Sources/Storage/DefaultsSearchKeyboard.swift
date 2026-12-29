import Domain
import Foundation

/// Which keyboard the search is typed on, in the app's preferences, on
/// this Apple TV only. One answer for the device: a household learns
/// one keyboard, whoever holds the remote.
///
/// A launch argument of the same name (`-searchKeyboard system`)
/// answers for one run, as every argument does, and is never kept.
public final class DefaultsSearchKeyboard: SearchKeyboardStore, @unchecked Sendable {
    static let key = "searchKeyboard"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Anything else under the key is read as nothing chosen.
    public func keyboard() -> SearchKeyboard {
        defaults.string(forKey: Self.key).flatMap(SearchKeyboard.init(rawValue:)) ?? .standard
    }

    public func keep(_ keyboard: SearchKeyboard) {
        defaults.set(keyboard.rawValue, forKey: Self.key)
    }
}
