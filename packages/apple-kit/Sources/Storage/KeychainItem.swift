import Foundation
import Security

/// One generic-password item of the app's, by its service (the app's
/// bundle id) and its account: what is a credential is kept here and not
/// in the preferences. The ways to a server keep theirs in one.
public struct KeychainItem: Sendable {
    let service: String
    let account: String
    let staysOnThisDevice: Bool

    /// `staysOnThisDevice`: the item is never carried to another device,
    /// not by a backup either.
    public init(service: String, account: String, staysOnThisDevice: Bool = false) {
        self.service = service
        self.account = account
        self.staysOnThisDevice = staysOnThisDevice
    }

    var accessible: CFString {
        staysOnThisDevice ? kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly : kSecAttrAccessibleAfterFirstUnlock
    }

    private var identity: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
    }

    public func read() -> String? {
        var query = identity
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
              let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Nil removes the item. False when the Keychain refused.
    public func write(_ value: String?) -> Bool {
        let removed = SecItemDelete(identity as CFDictionary)
        guard let value else { return removed == errSecSuccess || removed == errSecItemNotFound }
        var item = identity
        item[kSecValueData] = Data(value.utf8)
        item[kSecAttrAccessible] = accessible
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
