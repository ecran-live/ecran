import Security
@testable import Storage
import Testing

/// Which items may be carried to another device. (What an item holds is
/// the Keychain's, which these tests do not write to.)
@Suite struct KeychainItemTests {
    @Test func anItemStaysOnThisDeviceWhereThatIsAsked() {
        #expect(KeychainItem(service: "test", account: "a", staysOnThisDevice: true).accessible == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly)
        #expect(KeychainItem(service: "test", account: "a").accessible == kSecAttrAccessibleAfterFirstUnlock)
    }
}
