import CryptoKit
import Foundation

/// A public key a release's list may be signed by.
public struct ReleaseKey: Equatable, Sendable {
    let point: [UInt8]
}

/// A text held to a signature of OpenSSH's own making: the proof that a
/// release's list is the project's.
///
/// The list is signed with `ssh-keygen -Y sign`, and read here as
/// OpenSSH's PROTOCOL.sshsig writes a signature: between two lines, base64
/// of "SSHSIG", a version, the signer's public key, a namespace, a reserved
/// string, the name of a hash and the signature. What is signed is not the
/// text itself but "SSHSIG", the namespace, the reserved string, the
/// hash's name and the text's hash.
///
/// Only Ed25519 is read, only a signature by one of the keys handed in,
/// and only one made for the namespace asked for. Every way a text is not
/// held is one answer: whoever sent it learns nothing from being refused.
/// It is the server's `internal/signed`, in Swift, and both are held to
/// the same vectors.
public enum ReleaseSignature {
    static let begin = Array("-----BEGIN SSH SIGNATURE-----".utf8)
    static let end = Array("-----END SSH SIGNATURE-----".utf8)
    static let magic = Array("SSHSIG".utf8)
    static let kind = Array("ssh-ed25519".utf8)
    /// The most a signature's lines are read: one of Ed25519 is some 300
    /// bytes.
    static let armoredMost = 2 << 10

    /// Reads keys from the lines of a file of allowed signers: who,
    /// "ssh-ed25519", the key in base64, and anything after. A line that
    /// is empty or begins with "#" says nothing. A line that is none of
    /// these makes the whole file unread: a key that is passed over would
    /// be a key that is not trusted, without a word.
    public static func keys(_ lines: String) -> [ReleaseKey]? {
        var read: [ReleaseKey] = []
        for line in Array(lines.utf8).split(separator: 0x0A, omittingEmptySubsequences: false) {
            let line = Bytes.trimmed(line)
            if line.isEmpty || line.first == UInt8(ascii: "#") { continue }
            let fields = line.split(whereSeparator: Bytes.isSpace)
            guard fields.count >= 3, fields[1].elementsEqual(kind),
                  let blob = Data(base64Encoded: Data(fields[2])), let point = key([UInt8](blob)[...]) else { return nil }
            read.append(ReleaseKey(point: point))
        }
        return read
    }

    /// Whether a text is held by its signature: made by one of the keys,
    /// for the namespace, over the text as it stands, byte for byte.
    public static func holds(_ text: Data, signature armored: Data, by trusted: [ReleaseKey], for namespace: String) -> Bool {
        guard armored.count <= armoredMost else { return false }
        // As a checkout on Windows ends its lines, too.
        let lines = Bytes.trimmed(Bytes.split([UInt8](armored)[...], by: [0x0D, 0x0A]).map(Array.init).joined(separator: [0x0A]).map { $0 }[...])
        guard Bytes.begins(lines, with: begin + [0x0A]), Bytes.ends(lines, with: [0x0A] + end), lines.count >= begin.count + end.count + 1 else { return false }
        let body = lines.dropFirst(begin.count).dropLast(end.count).filter { $0 != 0x0A }
        guard let decoded = Data(base64Encoded: Data(body)) else { return false }
        let blob = [UInt8](decoded)
        guard Bytes.begins(blob[...], with: magic), blob.count >= magic.count + 4,
              blob[magic.count..<(magic.count + 4)].elementsEqual([0, 0, 0, 1]) else { return false }
        var rest = blob[(magic.count + 4)...]
        var strings: [ArraySlice<UInt8>] = []
        for _ in 0..<5 {
            guard let (one, after) = take(rest) else { return false }
            strings.append(one)
            rest = after
        }
        guard rest.isEmpty else { return false }
        let (signer, reserved, hash, signature) = (strings[0], strings[2], strings[3], strings[4])
        guard let theirs = key(signer), trusted.contains(where: { $0.point == theirs }) else { return false }
        let digest: [UInt8]
        if hash.elementsEqual("sha512".utf8) {
            digest = Array(SHA512.hash(data: text))
        } else if hash.elementsEqual("sha256".utf8) {
            digest = Array(SHA256.hash(data: text))
        } else {
            return false
        }
        guard let (name, after) = take(signature), name.elementsEqual(kind),
              let (raw, last) = take(after), raw.count == 64, last.isEmpty else { return false }
        // Held over the namespace that was asked for, whatever the lines
        // say theirs is: the namespace is what a signature was made for,
        // and a signature the same key made of the same bytes for another
        // use does not hold here.
        guard let key = try? Curve25519.Signing.PublicKey(rawRepresentation: Data(theirs)) else { return false }
        return key.isValidSignature(Data(raw), for: Data(signed(namespace: Array(namespace.utf8), reserved: Array(reserved), hash: Array(hash), digest: digest)))
    }

    /// What a signature is made over: not the text, but these.
    static func signed(namespace: [UInt8], reserved: [UInt8], hash: [UInt8], digest: [UInt8]) -> [UInt8] {
        var signed = magic
        for one in [namespace, reserved, hash, digest] { put(one, to: &signed) }
        return signed
    }

    /// Reads one string as SSH writes it: four bytes of its length, then
    /// its bytes.
    static func take(_ from: ArraySlice<UInt8>) -> (one: ArraySlice<UInt8>, rest: ArraySlice<UInt8>)? {
        guard from.count >= 4 else { return nil }
        let length = from.prefix(4).reduce(0) { $0 << 8 | Int($1) }
        guard length <= from.count - 4 else { return nil }
        let begins = from.startIndex + 4
        return (from[begins..<(begins + length)], from[(begins + length)...])
    }

    static func put(_ one: [UInt8], to bytes: inout [UInt8]) {
        let length = UInt32(one.count)
        bytes.append(contentsOf: [UInt8(length >> 24), UInt8(length >> 16 & 0xFF), UInt8(length >> 8 & 0xFF), UInt8(length & 0xFF)])
        bytes.append(contentsOf: one)
    }

    /// Reads a public key as SSH writes it: its kind, then its 32 bytes.
    static func key(_ blob: ArraySlice<UInt8>) -> [UInt8]? {
        guard let (name, rest) = take(blob), name.elementsEqual(kind),
              let (point, last) = take(rest), point.count == 32, last.isEmpty else { return nil }
        return Array(point)
    }
}
