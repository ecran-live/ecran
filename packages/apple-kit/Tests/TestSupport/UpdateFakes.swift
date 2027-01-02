import CryptoKit
import Foundation
import Releases

/// A key made for a test, and a signature as OpenSSH's own tool writes
/// one, written here by hand: nothing of what reads a signature is used
/// to make one.
public struct TestSigner: Sendable {
    private let secret = Curve25519.Signing.PrivateKey()

    public init() {}

    private static func put(_ one: [UInt8], to bytes: inout [UInt8]) {
        let length = UInt32(one.count)
        bytes.append(contentsOf: [UInt8(length >> 24), UInt8(length >> 16 & 0xFF), UInt8(length >> 8 & 0xFF), UInt8(length & 0xFF)])
        bytes.append(contentsOf: one)
    }

    private var blob: [UInt8] {
        var blob: [UInt8] = []
        Self.put(Array("ssh-ed25519".utf8), to: &blob)
        Self.put(Array(secret.publicKey.rawRepresentation), to: &blob)
        return blob
    }

    /// The key as a build carries one.
    public var keys: [ReleaseKey] {
        ReleaseSignature.keys("tests@example.com ssh-ed25519 \(Data(blob).base64EncodedString())") ?? []
    }

    public func sign(_ text: Data, for namespace: String = "ecran-release") -> Data {
        var signed = Array("SSHSIG".utf8)
        for one in [Array(namespace.utf8), [], Array("sha512".utf8), Array(SHA512.hash(data: text))] { Self.put(one, to: &signed) }
        let raw = (try? secret.signature(for: Data(signed))) ?? Data()
        var signature: [UInt8] = []
        Self.put(Array("ssh-ed25519".utf8), to: &signature)
        Self.put(Array(raw), to: &signature)
        var whole = Array("SSHSIG".utf8) + [0, 0, 0, 1]
        for one in [blob, Array(namespace.utf8), [], Array("sha512".utf8), signature] { Self.put(one, to: &whole) }
        let lines = stride(from: 0, to: whole.count, by: 51).map { Data(whole[$0..<min($0 + 51, whole.count)]).base64EncodedString() }
        return Data(("-----BEGIN SSH SIGNATURE-----\n" + lines.joined(separator: "\n") + "\n-----END SSH SIGNATURE-----\n").utf8)
    }

    /// What the feed gives of a list: the list, and its signature's lines
    /// after it.
    public func answer(_ list: Data, for namespace: String = "ecran-release") -> Data {
        list + sign(list, for: namespace)
    }
}

/// A release's list of a version, with the image of Ecran for a Mac in it
/// where `image` is its bytes, and the server's files about it.
public func aReleaseList(_ version: String, safe: String = "0.0.1", image: Data? = Data("an image".utf8)) -> Data {
    var files = [("ecran-server-\(version)-linux-amd64", 28_286_447, String(repeating: "cd", count: 32)),
                 ("ecran-server-\(version)-macos.dmg", 41_000_000, String(repeating: "ef", count: 32))]
    if let image {
        files.append(("ecran-\(version)-macos.dmg", image.count, SHA256.hash(data: image).map { String(format: "%02x", $0) }.joined()))
    }
    files.sort { Array($0.0.utf8).lexicographicallyPrecedes(Array($1.0.utf8)) }
    return Data(("ecran-release 1\nversion \(version)\nday 2026-01-31\nsafe \(safe)\n" + files.map { "\($0.2)  \($0.1)  \($0.0)\n" }.joined()).utf8)
}

/// The update feed as a test has it: what it gives of each kind, and the
/// files it has, by their address's last part.
public final class FakeFeed: UpdateFeedAsking, @unchecked Sendable {
    public enum Given: Sendable {
        case answer(Data)
        case none
        case failure(NotHeard)
    }

    private let lock = NSLock()
    private var lists: [UpdateChannel: Given] = [:]
    private var files: [String: Result<Data, NotFetched>] = [:]
    private var askedKinds: [UpdateChannel] = []
    private var askedFiles: [String] = []

    public init() {}

    public func give(_ given: Given, of kind: UpdateChannel) { lock.withLock { lists[kind] = given } }
    public func have(_ bytes: Data, as name: String) { lock.withLock { files[name] = .success(bytes) } }
    public func fail(_ why: NotFetched, for name: String) { lock.withLock { files[name] = .failure(why) } }

    /// The kinds that were asked for, in order; and the files, as
    /// "<version>/<name>".
    public var asked: [UpdateChannel] { lock.withLock { askedKinds } }
    public var fetched: [String] { lock.withLock { askedFiles } }

    public func list(of kind: UpdateChannel) async throws(NotHeard) -> Data? {
        let given = lock.withLock {
            askedKinds.append(kind)
            return lists[kind] ?? .none
        }
        switch given {
        case .answer(let answer): return answer
        case .none: return nil
        case .failure(let why): throw why
        }
    }

    public func file(_ file: ReleaseFile, of version: ReleaseVersion, into: @escaping @Sendable (Data) throws -> Void) async throws(NotFetched) {
        let has = lock.withLock {
            askedFiles.append("\(version)/\(file.name)")
            return files[file.name]
        }
        guard let has else { throw .notThere }
        let bytes: Data
        switch has {
        case .success(let all): bytes = all
        case .failure(let why): throw why
        }
        // As the real one: never a byte more than the line says.
        guard Int64(bytes.count) <= file.size else { throw .notTheFile }
        do {
            // In two parts, as bytes come.
            let half = bytes.count / 2
            try into(bytes.prefix(half))
            try into(bytes.suffix(bytes.count - half))
        } catch {
            throw .notKept
        }
    }
}

/// Where a newer version's image is kept, in memory.
public final class MemoryImages: UpdateImages, @unchecked Sendable {
    private let lock = NSLock()
    private var files: [String: Data] = [:]
    /// Nothing can be written: a disk that is full.
    public var isFull = false

    public init() {}

    /// The names of what is kept.
    public var names: [String] { lock.withLock { files.keys.sorted() } }
    public func put(_ bytes: Data, as name: String) { lock.withLock { files[name] = bytes } }

    private static func sum(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }

    public func kept(_ name: String) -> (size: Int64, sha256: String)? {
        lock.withLock { files[name] }.map { (Int64($0.count), Self.sum($0)) }
    }

    public func begin() throws -> any ComingImage {
        if isFull { throw CocoaError(.fileWriteOutOfSpace) }
        lock.withLock { files = [:] }
        return Coming(into: self)
    }

    public func open(_ name: String) -> FileHandle? {
        guard let bytes = lock.withLock({ files[name] }) else { return nil }
        // A pipe's reading end, with the bytes in it: a file that is open.
        let pipe = Pipe()
        pipe.fileHandleForWriting.write(bytes.prefix(1 << 15))
        try? pipe.fileHandleForWriting.close()
        return pipe.fileHandleForReading
    }

    @discardableResult public func empty() -> Bool {
        lock.withLock { files = [:] }
        return true
    }

    private final class Coming: ComingImage, @unchecked Sendable {
        private let into: MemoryImages
        private let lock = NSLock()
        private var bytes = Data()

        init(into: MemoryImages) { self.into = into }

        func write(_ more: Data) throws { lock.withLock { bytes.append(more) } }
        func end() throws -> (size: Int64, sha256: String) { lock.withLock { (Int64(bytes.count), MemoryImages.sum(bytes)) } }
        func keep(as name: String) throws { into.put(lock.withLock { bytes }, as: name) }
    }
}

/// What an app keeps of its updates, in memory.
public final class MemoryUpdates: UpdateKeeping, @unchecked Sendable {
    private let lock = NSLock()
    private var chosen: UpdateChoice?
    private var answers: [UpdateChannel: Data] = [:]
    private var lastAsked: UpdateAsk?
    private var lastQuit: QuitInstall?

    public init() {}

    public func choice() -> UpdateChoice? { lock.withLock { chosen } }
    public func keep(_ choice: UpdateChoice) { lock.withLock { chosen = choice } }
    public func answer(of kind: UpdateChannel) -> Data? { lock.withLock { answers[kind] } }
    public func keep(_ answer: Data?, of kind: UpdateChannel) { lock.withLock { answers[kind] = answer } }
    public func asked() -> UpdateAsk? { lock.withLock { lastAsked } }
    public func keep(_ asked: UpdateAsk) { lock.withLock { lastAsked = asked } }
    public func quit() -> QuitInstall? { lock.withLock { lastQuit } }
    public func keep(_ quit: QuitInstall?) { lock.withLock { lastQuit = quit } }
}

/// The installer as a test has it: what it says of where the app is, how
/// it answers an install, and what it was handed.
public final class FakeInstaller: InstallerReaching, @unchecked Sendable {
    public struct Asked: Sendable {
        public let list: Data
        public let signature: Data
        public let opens: Bool
    }

    private let lock = NSLock()
    private var said: Install.Here?
    private var answer: InstallAnswer
    private var kept: [Asked] = []

    public init(here: Install.Here? = .installs, answers: InstallAnswer = .waits) {
        said = here
        answer = answers
    }

    public func answers(_ answer: InstallAnswer) { lock.withLock { self.answer = answer } }
    public var asked: [Asked] { lock.withLock { kept } }

    public func here(reply: @escaping @Sendable (Install.Here?) -> Void) {
        reply(lock.withLock { said })
    }

    public func install(_ handed: Install.Handed, opens: Bool, reply: @escaping @Sendable (InstallAnswer) -> Void) {
        reply(lock.withLock {
            kept.append(Asked(list: handed.list, signature: handed.signature, opens: opens))
            return answer
        })
    }
}
