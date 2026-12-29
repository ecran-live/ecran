import Domain
import Storage

/// The server this Apple TV is paired with, in one Keychain item of the
/// app's alone: its address, its key and the device's credential together,
/// so that none is there without the others. The item is never carried to
/// another device: a credential is one device's.
public struct KeychainServerStore: ServerLinkStore {
    private let item: KeychainItem

    /// `service` is the app's bundle id.
    public init(service: String) {
        item = KeychainItem(service: service, account: "server", staysOnThisDevice: true)
    }

    public func load() -> ServerLink? {
        item.read().flatMap(EcranLink.init(kept:))?.serverLink
    }

    @discardableResult
    public func save(_ link: ServerLink?) -> Bool {
        item.write(link?.kept)
    }
}
