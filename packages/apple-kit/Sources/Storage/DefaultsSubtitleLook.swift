import Domain
import Foundation

/// How the subtitles are drawn, in the app's preferences, on this Apple
/// TV only. `scope` keeps one profile's apart from another's; nil is
/// the first profile's.
public final class DefaultsSubtitleLook: SubtitleLookStore, @unchecked Sendable {
    static let key = "subtitleLook"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, scope: String? = nil) {
        self.defaults = defaults
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
    }

    /// Anything else under the key is read as nothing chosen.
    public func look() -> SubtitleLook {
        guard let kept = defaults.dictionary(forKey: key) else { return .standard }
        let size = (kept["size"] as? String).flatMap(SubtitleLook.Size.init(rawValue:)) ?? SubtitleLook.standard.size
        return SubtitleLook(size: size, hasBackground: kept["background"] as? Bool ?? SubtitleLook.standard.hasBackground)
    }

    public func keep(_ look: SubtitleLook) {
        defaults.set(["size": look.size.rawValue, "background": look.hasBackground], forKey: key)
    }

    public func forget() {
        defaults.removeObject(forKey: key)
    }
}
