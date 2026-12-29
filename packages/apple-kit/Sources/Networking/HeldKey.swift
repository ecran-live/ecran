import Foundation
import Security

/// The public key a server has to show before anything is sent to it: the
/// one it handed over when this device was paired. Nothing else of its
/// certificate is looked at, since nobody vouches for it: not its name, not
/// its days, so that neither a new address of the server's nor a wrong clock
/// ends anything.
///
/// The system asks at every connection it makes, once, before a byte of a
/// request is written.
public struct HeldKey: Hashable, Sendable {
    /// What comes before the point in the form a certificate carries such a
    /// key in (RFC 5480: an elliptic curve's, on P-256, uncompressed).
    private static let before: [UInt8] = [
        0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01,
        0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00,
    ]
    private let point: Data

    /// `whole`: the key as a certificate carries it (SubjectPublicKeyInfo).
    /// Nil for a key of another kind.
    public init?(_ whole: [UInt8]) {
        guard whole.count == Self.before.count + 65, whole.starts(with: Self.before), whole[Self.before.count] == 4 else { return nil }
        point = Data(whole.dropFirst(Self.before.count))
    }

    /// Whether who answers shows this key. That it holds the private half
    /// too is the handshake's to see to, which ends where it does not.
    public func isShown(by trust: SecTrust) -> Bool {
        guard let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let own = chain.first,
              let key = SecCertificateCopyKey(own), let shown = SecKeyCopyExternalRepresentation(key, nil) as Data? else { return false }
        return shown == point
    }
}
