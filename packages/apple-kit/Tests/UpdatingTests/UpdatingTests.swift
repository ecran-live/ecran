import CryptoKit
import Foundation
import Networking
import Releases
import Testing
@testable import Updating

/// A download that answers as a test says, and keeps what was asked of it.
private final class StubDownload: HTTPDownload, @unchecked Sendable {
    struct Asked: Equatable {
        let url: String
        let most: Int64
        let timeout: TimeInterval
        let within: TimeInterval
    }

    private let lock = NSLock()
    private var kept: [Asked] = []
    var ends: Result<Downloaded, HTTPError> = .success(.status(200))
    var body = Data()

    var asked: [Asked] { lock.withLock { kept } }

    func get(_ url: URL, most: Int64, timeout: TimeInterval, within: TimeInterval,
             into: @escaping @Sendable (Data) throws -> Void) async throws -> Downloaded {
        lock.withLock { kept.append(Asked(url: url.absoluteString, most: most, timeout: timeout, within: within)) }
        let ended = try ends.get()
        if ended == .status(200) {
            do { try into(body) } catch { return .notTaken }
        }
        return ended
    }
}

@Suite struct HTTPUpdateFeedTests {
    @Test func aListIsAskedForAtTheFeedsAddressOfItsKindWithinAListsSize() async throws {
        let download = StubDownload()
        download.body = Data("what the feed gave".utf8)
        let feed = HTTPUpdateFeed(download: download)
        #expect(try await feed.list(of: .stable) == Data("what the feed gave".utf8))
        #expect(try await feed.list(of: .beta) == Data("what the feed gave".utf8))
        #expect(download.asked == [
            .init(url: "https://updates.ecran.live/stable.txt", most: 16 << 10, timeout: 30, within: 30),
            .init(url: "https://updates.ecran.live/beta.txt", most: 16 << 10, timeout: 30, within: 30),
        ])
    }

    @Test func whatIsNoListIsSaidInOneWordThatCarriesNothingOfTheAnswer() async throws {
        let download = StubDownload()
        let feed = HTTPUpdateFeed(download: download)
        // The feed says that it has none of the kind.
        download.ends = .success(.status(404))
        #expect(try await feed.list(of: .beta) == nil)
        func word() async -> NotHeard? {
            do {
                _ = try await feed.list(of: .stable)
                return nil
            } catch {
                return error
            }
        }
        download.ends = .success(.longer)
        #expect(await word() == .tooLarge)
        // An answer that sends on to another address is no list, and
        // neither is a failure of the feed's own.
        for status in [301, 302, 403, 500, 204] {
            download.ends = .success(.status(status))
            #expect(await word() == .nothingToGive)
        }
        for failure in [HTTPError.timedOut(seconds: 30), .unreachable("no route to 192.0.2.10"), .notSecure(host: "updates.ecran.live")] {
            download.ends = .failure(failure)
            #expect(await word() == .notReached)
        }
    }

    @Test func aFileIsAskedForUnderItsVersionAndNeverAByteMoreThanItsLineSays() async throws {
        let download = StubDownload()
        download.body = Data("an image".utf8)
        let feed = HTTPUpdateFeed(download: download)
        let version = try #require(ReleaseVersion("0.1.0-beta.4"))
        let file = ReleaseFile(name: "ecran-0.1.0-beta.4-macos.dmg", size: 47_187_480, sha256: String(repeating: "ab", count: 32))
        let came = Came()
        try await feed.file(file, of: version) { came.add($0) }
        #expect(came.all == Data("an image".utf8))
        #expect(download.asked == [.init(url: "https://updates.ecran.live/releases/0.1.0-beta.4/ecran-0.1.0-beta.4-macos.dmg",
                                         most: 47_187_480, timeout: 30, within: 30 * 60)])

        func word(into: @escaping @Sendable (Data) throws -> Void = { _ in }) async -> NotFetched? {
            do {
                try await feed.file(file, of: version, into: into)
                return nil
            } catch {
                return error
            }
        }
        // Longer than its line: not the file, however it begins.
        download.ends = .success(.longer)
        #expect(await word() == .notTheFile)
        download.ends = .success(.status(404))
        #expect(await word() == .notThere)
        download.ends = .success(.status(302))
        #expect(await word() == .notThere)
        download.ends = .failure(.timedOut(seconds: 30))
        #expect(await word() == .notReached)
        // What could not be written is the file not kept, and no failure
        // of the feed's.
        download.ends = .success(.status(200))
        #expect(await word { _ in throw CocoaError(.fileWriteOutOfSpace) } == .notKept)
    }

    private final class Came: @unchecked Sendable {
        private let lock = NSLock()
        private var bytes = Data()
        func add(_ more: Data) { lock.withLock { bytes.append(more) } }
        var all: Data { lock.withLock { bytes } }
    }
}

@Suite struct FolderImagesTests {
    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ecran-updates-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func names(in folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }

    @Test func aFileComesUnderNoReleasesNameAndIsKeptUnderOneWithItsHash() throws {
        let folder = try folder().appendingPathComponent("updates", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let images = FolderImages(folder: folder)
        #expect(images.kept("ecran-0.2.0-macos.dmg") == nil && images.open("ecran-0.2.0-macos.dmg") == nil)

        let bytes = Data((0..<300_000).map { UInt8(truncatingIfNeeded: $0) })
        let coming = try images.begin()
        try coming.write(bytes.prefix(1000))
        // While it comes it has no release's name.
        #expect(names(in: folder) == ["coming.new-file"])
        try coming.write(bytes.dropFirst(1000))
        let came = try coming.end()
        #expect(came.size == 300_000)
        #expect(came.sha256 == SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined())
        // Nothing more is written once it ended.
        #expect(throws: (any Error).self) { try coming.write(Data([1])) }
        try coming.keep(as: "ecran-0.2.0-macos.dmg")
        #expect(names(in: folder) == ["ecran-0.2.0-macos.dmg"])

        // What is kept is said by its bytes as they stand, read anew.
        let kept = try #require(images.kept("ecran-0.2.0-macos.dmg"))
        #expect(kept.size == came.size && kept.sha256 == came.sha256)
        try Data("changed".utf8).write(to: folder.appendingPathComponent("ecran-0.2.0-macos.dmg"))
        #expect(images.kept("ecran-0.2.0-macos.dmg")?.sha256 != came.sha256)
        let open = try #require(images.open("ecran-0.2.0-macos.dmg"))
        #expect(try open.readToEnd() == Data("changed".utf8))

        // One file at the most: the next that comes takes the place.
        let next = try images.begin()
        #expect(names(in: folder) == ["coming.new-file"])
        try next.write(Data("b".utf8))
        _ = try next.end()
        try next.keep(as: "ecran-0.2.1-macos.dmg")
        #expect(names(in: folder) == ["ecran-0.2.1-macos.dmg"])
        #expect(images.empty())
        #expect(names(in: folder).isEmpty)
    }

    @Test func aNameIsAReleasesFilesAndNoPath() throws {
        let outside = try folder()
        defer { try? FileManager.default.removeItem(at: outside) }
        let folder = outside.appendingPathComponent("updates", isDirectory: true)
        try Data("not the app's".utf8).write(to: outside.appendingPathComponent("beside.dmg"))
        let images = FolderImages(folder: folder)
        for name in ["../beside.dmg", "/etc/hosts", "a/b.dmg", "", ".hidden", "-x", "Ecran.dmg", "ecran 1.dmg", String(repeating: "a", count: 97)] {
            #expect(images.kept(name) == nil, "\(name)")
            #expect(images.open(name) == nil, "\(name)")
            let coming = try images.begin()
            try coming.write(Data("x".utf8))
            _ = try coming.end()
            #expect(throws: (any Error).self, "\(name)") { try coming.keep(as: name) }
        }
        #expect(names(in: outside) == ["beside.dmg", "updates"])
        #expect(try Data(contentsOf: outside.appendingPathComponent("beside.dmg")) == Data("not the app's".utf8))
        // A file is not given a name before its writing ended.
        let coming = try images.begin()
        try coming.write(Data("x".utf8))
        #expect(throws: (any Error).self) { try coming.keep(as: "ecran-0.2.0-macos.dmg") }
    }
}

@Suite struct DefaultsUpdatesTests {
    private func defaults() throws -> (UserDefaults, String) {
        let name = "live.ecran.tests.updates.\(UUID().uuidString)"
        return (try #require(UserDefaults(suiteName: name)), name)
    }

    @Test func whatWasChosenAndHeldIsKeptAndReadBackStrictly() throws {
        let (defaults, name) = try defaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let kept = DefaultsUpdates(defaults: defaults)
        // Nothing until somebody chose, asked or quit.
        #expect(kept.choice() == nil && kept.asked() == nil && kept.quit() == nil)
        #expect(kept.answer(of: .stable) == nil && kept.answer(of: .beta) == nil)

        let choice = UpdateChoice(check: .security, channel: .beta, fetches: false, installsAtQuit: true)
        kept.keep(choice)
        #expect(DefaultsUpdates(defaults: defaults).choice() == choice)
        // A word that is none of a choice's is no choice.
        defaults.set(["check": "everything", "channel": "beta", "fetches": false, "installsAtQuit": true] as [String: Any], forKey: "updates.choice")
        #expect(kept.choice() == nil)
        defaults.set(["check": "all", "channel": "beta", "fetches": "yes", "installsAtQuit": true] as [String: Any], forKey: "updates.choice")
        #expect(kept.choice() == nil)

        let asked = UpdateAsk(at: Date(timeIntervalSince1970: 1_800_000_000), heard: false)
        kept.keep(asked)
        #expect(kept.asked() == asked)

        // An answer of each kind, each its own; and none larger than an
        // answer is.
        kept.keep(Data("the stable's".utf8), of: .stable)
        kept.keep(Data("the beta's".utf8), of: .beta)
        #expect(kept.answer(of: .stable) == Data("the stable's".utf8) && kept.answer(of: .beta) == Data("the beta's".utf8))
        kept.keep(nil, of: .beta)
        #expect(kept.answer(of: .beta) == nil && kept.answer(of: .stable) != nil)
        kept.keep(Data(repeating: 1, count: UpdateFeed.answerMost + 1), of: .stable)
        #expect(kept.answer(of: .stable) == nil)
        defaults.set(Data(repeating: 1, count: UpdateFeed.answerMost + 1), forKey: "updates.answer.stable")
        #expect(kept.answer(of: .stable) == nil)

        // The version a quit was to install, with how the ask ended where
        // it was answered.
        let version = try #require(ReleaseVersion("0.2.0-beta.1"))
        kept.keep(QuitInstall(version: version))
        #expect(kept.quit() == QuitInstall(version: version, answer: nil))
        kept.keep(QuitInstall(version: version, answer: .not(.notSignedAsThisOne)))
        #expect(kept.quit() == QuitInstall(version: version, answer: .not(.notSignedAsThisOne)))
        defaults.set(["version": "1.2"], forKey: "updates.quit")
        #expect(kept.quit() == nil)
        kept.keep(QuitInstall(version: version, answer: .waits))
        kept.keep(nil as QuitInstall?)
        #expect(kept.quit() == nil)
    }
}
