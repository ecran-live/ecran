import CryptoKit
import Foundation
import Testing
@testable import Releases

@Test func aSignatureIsHeldAndRefusedAsTheVectorsSay() throws {
    let vectors = try ReleaseVectors.read().signature
    #expect(vectors.held.count >= 4 && vectors.refused.count >= 20)
    func holds(_ one: ReleaseVectors.Signature.Case) throws -> Bool {
        let keys = try #require(ReleaseSignature.keys(one.keys ?? vectors.keys), "\(one.what)")
        return ReleaseSignature.holds(Data((one.text ?? vectors.text).utf8), signature: Data((one.signature ?? vectors.signature).utf8), by: keys, for: one.namespace ?? vectors.namespace)
    }
    for one in vectors.held {
        #expect(try holds(one), "\(one.what) is not held")
    }
    for one in vectors.refused {
        #expect(try !holds(one), "\(one.what) is held")
    }
}

/// A key made for one test, and gone with it.
struct TestKey {
    let secret = Curve25519.Signing.PrivateKey()

    var blob: [UInt8] {
        var blob: [UInt8] = []
        ReleaseSignature.put(ReleaseSignature.kind, to: &blob)
        ReleaseSignature.put(Array(secret.publicKey.rawRepresentation), to: &blob)
        return blob
    }

    /// The key as a line of a file of allowed signers.
    var line: String { "tests@example.com ssh-ed25519 \(Data(blob).base64EncodedString())" }
    var keys: [ReleaseKey] { ReleaseSignature.keys(line) ?? [] }

    /// A signature as OpenSSH writes one, made here.
    func sign(_ text: Data, for namespace: String = Release.namespace, hash: String = "sha512") throws -> Data {
        let digest = hash == "sha256" ? Array(SHA256.hash(data: text)) : Array(SHA512.hash(data: text))
        let raw = try secret.signature(for: Data(ReleaseSignature.signed(namespace: Array(namespace.utf8), reserved: [], hash: Array(hash.utf8), digest: digest)))
        var signature: [UInt8] = []
        ReleaseSignature.put(ReleaseSignature.kind, to: &signature)
        ReleaseSignature.put(Array(raw), to: &signature)
        var blob = ReleaseSignature.magic + [0, 0, 0, 1]
        for one in [self.blob, Array(namespace.utf8), [], Array(hash.utf8), signature] { ReleaseSignature.put(one, to: &blob) }
        let lines = stride(from: 0, to: blob.count, by: 51).map { Data(blob[$0..<min($0 + 51, blob.count)]).base64EncodedString() }
        return Data(("-----BEGIN SSH SIGNATURE-----\n" + lines.joined(separator: "\n") + "\n-----END SSH SIGNATURE-----\n").utf8)
    }
}

@Test func aSignatureMadeHereIsHeldOnlyByItsKeyForItsUseOverItsText() throws {
    let key = TestKey(), other = TestKey()
    let text = Data("a list\n".utf8)
    for hash in ["sha512", "sha256"] {
        let signature = try key.sign(text, hash: hash)
        #expect(ReleaseSignature.holds(text, signature: signature, by: key.keys, for: Release.namespace), "\(hash)")
        #expect(ReleaseSignature.holds(text, signature: signature, by: other.keys + key.keys, for: Release.namespace), "\(hash)")
        #expect(!ReleaseSignature.holds(text, signature: signature, by: other.keys, for: Release.namespace))
        #expect(!ReleaseSignature.holds(text, signature: signature, by: [], for: Release.namespace))
        #expect(!ReleaseSignature.holds(text, signature: signature, by: key.keys, for: "ecran-dry-run"))
        #expect(!ReleaseSignature.holds(Data("a list\n\n".utf8), signature: signature, by: key.keys, for: Release.namespace))
    }
    // A signature the same key made for another use holds nothing here.
    #expect(!ReleaseSignature.holds(text, signature: try key.sign(text, for: "git"), by: key.keys, for: Release.namespace))
    // A hash that is not taken.
    #expect(!ReleaseSignature.holds(text, signature: try key.sign(text, hash: "md5"), by: key.keys, for: Release.namespace))
}

@Test func aFileOfKeysIsReadWholeOrNotAtAll() {
    let key = TestKey()
    #expect(ReleaseSignature.keys("# the key in use\n\n\(key.line) a word after\r\n  # the spare\n\(key.line)\n")?.count == 2)
    #expect(ReleaseSignature.keys("# none yet\n")?.isEmpty == true)
    // A line that is no key is not passed over.
    for line in ["tests@example.com ssh-rsa AAAA", "tests@example.com ssh-ed25519", "tests@example.com ssh-ed25519 !!!!", "tests@example.com ssh-ed25519 AAAA", "ssh-ed25519 \(key.line.split(separator: " ")[2])"] {
        #expect(ReleaseSignature.keys(key.line + "\n" + line + "\n") == nil, "\(line)")
    }
}

/// A build carries the project's two keys: one that carried none would
/// trust no list, without a word.
@Test func theBuildCarriesTheProjectsTwoKeys() {
    #expect(ReleaseKeys.projects.count == 2)
    #expect(ReleaseKeys.projects[0] != ReleaseKeys.projects[1])
}
