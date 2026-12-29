import Domain
import Foundation

/// Who watches on this Apple TV, in the app's preferences.
public final class DefaultsProfileStore: ProfileStore, @unchecked Sendable {
    static let key = "profiles"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Anything else under the key, or a list with nobody in it, is read
    /// as nothing kept.
    public func load() -> ProfileRoster? {
        guard let data = defaults.data(forKey: Self.key), let kept = try? JSONDecoder().decode(Kept.self, from: data),
              !kept.profiles.isEmpty else { return nil }
        let profiles = kept.profiles.map { Profile(id: $0.id, name: $0.name, colour: $0.colour, picture: $0.picture) }
        return ProfileRoster(profiles: profiles, currentID: kept.current)
    }

    public func save(_ roster: ProfileRoster) {
        let kept = Kept(profiles: roster.profiles.map { Kept.One(id: $0.id, name: $0.name, colour: $0.colour, picture: $0.picture) },
                        current: roster.currentID)
        defaults.set(try? JSONEncoder().encode(kept), forKey: Self.key)
    }

    // How it is written. Nothing outside this file sees these shapes.

    private struct Kept: Codable {
        struct One: Codable {
            var id: String
            var name: String
            var colour: Int
            /// Absent in what was kept before profiles had pictures.
            var picture: String?
        }

        var profiles: [One]
        var current: String
    }
}
