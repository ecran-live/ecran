import Domain
import Foundation

/// What this device keeps of telling a server its profiles, in the app's
/// preferences: to which server its own went up, and what was changed
/// here that the server has not heard of.
public final class DefaultsProfileTelling: ProfileTellingStore, @unchecked Sendable {
    static let key = "profileTelling"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Anything else under the key is read as nothing kept.
    public func load() -> ProfileTelling {
        guard let data = defaults.data(forKey: Self.key), let kept = try? JSONDecoder().decode(Kept.self, from: data) else { return ProfileTelling() }
        return ProfileTelling(sentTo: kept.sentTo, untoldKept: Set(kept.kept), untoldRemoved: Set(kept.removed),
                              standingOf: kept.standingOf, isAGuests: kept.guest ?? false,
                              // Told an earlier sentence is told less than is kept now.
                              guestWasTold: (kept.told ?? false) && (kept.sentence ?? 1) >= ProfileTelling.sentence)
    }

    public func save(_ telling: ProfileTelling) {
        let kept = Kept(sentTo: telling.sentTo, kept: telling.untoldKept.sorted(), removed: telling.untoldRemoved.sorted(),
                        standingOf: telling.standingOf, guest: telling.isAGuests, told: telling.guestWasTold,
                        sentence: telling.guestWasTold ? ProfileTelling.sentence : nil)
        defaults.set(try? JSONEncoder().encode(kept), forKey: Self.key)
    }

    // How it is written. Nothing outside this file sees this shape.

    private struct Kept: Codable {
        var sentTo: String?
        var kept: [String]
        var removed: [String]
        var standingOf: String?
        var guest: Bool?
        var told: Bool?
        /// Which sentence was read; without it, the first.
        var sentence: Int?
    }
}
