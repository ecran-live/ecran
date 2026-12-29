import Domain
import Foundation

/// The app this one replaces, reached the two ways tvOS allows between
/// apps of one maker: **its preferences in an App Group** both are
/// entitled to, where its last build leaves a copy of them under one
/// name; **its credentials in the Keychain where they are**, this app's
/// entitlements naming its access group beside this app's own.
///
/// The two names in the group are what the two apps agree on: `handover`
/// holds the copy, a property list; `handoverTaken` is this app's word
/// that it has it, at which the app before leaves no other.
public final class GroupHandover: HandoverSource, @unchecked Sendable {
    static let key = "handover"
    static let takenKey = "handoverTaken"

    private let defaults: UserDefaults?
    private let service: String
    private let secrets: any SecretShelf

    /// `group`: the App Group of the app before. `service`: its bundle
    /// id, under which it keeps its credentials.
    ///
    /// A build signed without that group has no such preferences on
    /// tvOS: nothing was left, as far as it can see.
    public convenience init(group: String, service: String) {
        let reachable = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil
        self.init(defaults: reachable ? UserDefaults(suiteName: group) : nil, service: service, secrets: KeychainShelf())
    }

    init(defaults: UserDefaults?, service: String, secrets: any SecretShelf) {
        self.defaults = defaults
        self.service = service
        self.secrets = secrets
    }

    /// The credentials alone are no handover: without the preferences
    /// there is nobody to watch with them.
    public func left() -> Handover? {
        guard let preferences = defaults?.data(forKey: Self.key) else { return nil }
        return Handover(preferences: preferences, secrets: secrets.all(service: service))
    }

    public func remove() {
        guard let defaults else { return }
        defaults.set(true, forKey: Self.takenKey)
        defaults.removeObject(forKey: Self.key)
    }
}
