import Domain
import Foundation

/// A handover taken into this app's own preferences and Keychain.
///
/// Every preference keeps its name: the app before kept them as this
/// one does, per profile too. Every credential keeps its name, under
/// this app's service in place of the other's; one this app already has
/// is left as it is.
public final class DefaultsHandoverKeep: HandoverKeep, @unchecked Sendable {
    static let takenKey = "handoverTaken"

    private let defaults: UserDefaults
    private let domain: String
    private let service: String
    private let secrets: any SecretShelf

    /// `service`: this app's bundle id, which its preferences are kept
    /// under, and its credentials in the Keychain.
    public convenience init(defaults: UserDefaults = .standard, service: String) {
        self.init(defaults: defaults, domain: service, service: service, secrets: KeychainShelf())
    }

    init(defaults: UserDefaults, domain: String, service: String, secrets: any SecretShelf) {
        self.defaults = defaults
        self.domain = domain
        self.service = service
        self.secrets = secrets
    }

    public var taken: Bool { defaults.bool(forKey: Self.takenKey) }

    public var holdsNothing: Bool { defaults.persistentDomain(forName: domain)?.isEmpty ?? true }

    public func take(_ handover: Handover) -> HandoverCount? {
        guard let list = try? PropertyListSerialization.propertyList(from: handover.preferences, format: nil),
              let preferences = list as? [String: Any] else { return nil }
        for (name, value) in preferences {
            defaults.set(value, forKey: name)
        }
        let own = secrets.all(service: service)
        let kept = handover.secrets.filter { own[$0.key] != nil || secrets.keep($0.value, service: service, name: $0.key) }
        defaults.set(true, forKey: Self.takenKey)
        return HandoverCount(preferences: preferences.count, secrets: kept.count)
    }
}
