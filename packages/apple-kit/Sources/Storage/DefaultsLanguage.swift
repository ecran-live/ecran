import Domain
import Foundation

/// Which language the app speaks, in the app's preferences, on this
/// Apple TV only. One answer for the device: the screens are read by
/// whoever is in the room, whoever holds the remote.
///
/// A launch argument of the same name (`-appLanguage ro`) answers for
/// one run, as every argument does, and is never kept.
public final class DefaultsLanguage: LanguageStore, @unchecked Sendable {
    static let key = "appLanguage"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Anything else under the key is read as nothing chosen.
    public func language() -> AppLanguage? {
        defaults.string(forKey: Self.key).flatMap(AppLanguage.init(rawValue:))
    }

    public func keep(_ language: AppLanguage) {
        defaults.set(language.rawValue, forKey: Self.key)
    }
}
