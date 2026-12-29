import Domain
import Foundation

/// Which subtitles somebody reads where nothing was chosen for a title,
/// in the app's preferences, on this Apple TV only. `scope` keeps one
/// profile's apart from another's; nil is the first profile's.
public final class DefaultsSubtitleLanguage: SubtitleLanguageStore, @unchecked Sendable {
    static let key = "subtitleLanguage"
    /// How "none" is written: no language is spelt so.
    private static let off = "off"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, scope: String? = nil) {
        self.defaults = defaults
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
    }

    /// Anything else under the key is read as nothing chosen.
    public func language() -> SubtitleLanguage {
        guard let kept = defaults.string(forKey: key), !kept.isEmpty else { return .standard }
        return kept == Self.off ? .off : .language(kept)
    }

    public func keep(_ language: SubtitleLanguage) {
        switch language {
        case .off: defaults.set(Self.off, forKey: key)
        case .language(let code): defaults.set(code, forKey: key)
        }
    }

    public func forget() {
        defaults.removeObject(forKey: key)
    }
}
