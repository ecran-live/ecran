#if os(macOS)
import Foundation
import Security

/// What the system says of who signed a program or an app. The one place
/// that asks it.
public enum AppSignature {
    /// The team that signed the program that runs and the identifier it
    /// was signed under; nothing where nobody signed it, or no team did.
    public static func own() -> (team: String, identifier: String)? {
        var running: SecCode?
        guard SecCodeCopySelf([], &running) == errSecSuccess, let running else { return nil }
        var code: SecStaticCode?
        guard SecCodeCopyStaticCode(running, [], &code) == errSecSuccess, let code else { return nil }
        var told: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &told) == errSecSuccess,
              let facts = told as? [String: Any],
              let team = facts[kSecCodeInfoTeamIdentifier as String] as? String,
              let identifier = facts[kSecCodeInfoIdentifier as String] as? String else { return nil }
        return (team, identifier)
    }

    /// Whether an app, or a bundle in one, is signed whole, every program
    /// in it and for each processor, and meets a requirement. Anything the
    /// system does not say yes to is no.
    public static func holds(_ code: URL, to requirement: String) -> Bool {
        var found: SecStaticCode?
        guard SecStaticCodeCreateWithPath(code as CFURL, [], &found) == errSecSuccess, let found else { return false }
        var wanted: SecRequirement?
        guard SecRequirementCreateWithString(requirement as CFString, [], &wanted) == errSecSuccess, let wanted else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(found, flags, wanted) == errSecSuccess
    }
}
#endif
