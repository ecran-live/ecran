import Foundation
import Security

/// Credentials by service and name, as a handover reads and writes
/// them: the Keychain, or a stand-in where there is none (the package's
/// tests).
protocol SecretShelf: Sendable {
    /// Every credential kept under a service, by its name.
    func all(service: String) -> [String: Data]
    /// False when it could not be kept.
    func keep(_ secret: Data, service: String, name: String) -> Bool
}

/// The Keychain's generic passwords.
///
/// A query names no access group, so it reads every group this app's
/// entitlements name: its own, and that of an app it replaces where the
/// build names one. What is added goes into the first of them, its own.
struct KeychainShelf: SecretShelf {
    func all(service: String) -> [String: Data] {
        let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecMatchLimit: kSecMatchLimitAll,
                                      kSecReturnAttributes: true, kSecReturnData: true]
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let items = found as? [[CFString: Any]] else { return [:] }
        var secrets: [String: Data] = [:]
        for item in items {
            guard let name = item[kSecAttrAccount] as? String, let data = item[kSecValueData] as? Data else { continue }
            secrets[name] = data
        }
        return secrets
    }

    func keep(_ secret: Data, service: String, name: String) -> Bool {
        let identity: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: name]
        SecItemDelete(identity as CFDictionary)
        var item = identity
        item[kSecValueData] = secret
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
