import Foundation

/// A GET client that keeps answers on disk, for a source that changes by
/// the day and is asked over a link that may be bad (the catalogue's
/// browse rows are half a megabyte each).
///
/// - An answer younger than `freshFor` is given from disk; nothing is asked.
/// - An older one is asked for again. If that fails, the old answer is
///   given all the same: yesterday's row beats an empty screen.
/// - With `givenOldFor`: an older one that is younger than that is given
///   at once, and a newer one is asked for behind it, for whoever asks
///   next (before that, a row whose hour was
///   up waited for the server, up to its whole deadline on a bad link,
///   with its list lying on the disk). One ask per answer at a time.
/// - `outdate()`: something newer than every kept answer is known. Each
///   is then asked for again and waited for, whatever its age; the old
///   one still stands in when the asking fails.
///
/// Never put in front of the server's stream lists: those must be asked
/// afresh. Its charts are the one thing of the server's that is kept (they
/// too change by the day). The server's URLs hold the install token: the
/// files here are named by a hash, so no URL is written to disk.
public struct CachingHTTPClient: HTTPClient {
    private let base: any HTTPClient
    private let directory: URL
    private let freshFor: TimeInterval
    private let givenOldFor: TimeInterval?
    private let now: @Sendable () -> Date
    private let behind = AsksBehind()

    /// `givenOldFor`: how old a kept answer may be and still be given
    /// without waiting for a newer one; nil: none that is past
    /// `freshFor` is.
    public init(base: any HTTPClient, directory: URL, freshFor: TimeInterval, givenOldFor: TimeInterval? = nil,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.base = base
        self.directory = directory
        self.freshFor = freshFor
        self.givenOldFor = givenOldFor
        self.now = now
    }

    public func get(_ url: URL, timeout: TimeInterval) async throws -> Data {
        let file = directory.appendingPathComponent(Self.name(for: url))
        let kept = Self.read(file)
        if let kept, !isOutdated(kept.written) {
            let age = now().timeIntervalSince(kept.written)
            if age < freshFor { return kept.data }
            if let givenOldFor, age < givenOldFor {
                askBehind(url, into: file, timeout: timeout)
                return kept.data
            }
        }
        do {
            return try await ask(url, into: file, timeout: timeout)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if let kept { return kept.data }
            throw error
        }
    }

    /// Everything kept until now is old, whatever its age: the source
    /// is known to have something newer. It holds across launches.
    public func outdate() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let marker = directory.appendingPathComponent(Self.marker)
        FileManager.default.createFile(atPath: marker.path, contents: nil)
        try? FileManager.default.setAttributes([.modificationDate: now()], ofItemAtPath: marker.path)
    }

    /// Named as no answer's file is.
    private static let marker = "outdated"

    private func isOutdated(_ written: Date) -> Bool {
        let marker = directory.appendingPathComponent(Self.marker)
        guard let at = (try? marker.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return false }
        return written <= at
    }

    private func ask(_ url: URL, into file: URL, timeout: TimeInterval) async throws -> Data {
        let data = try await base.get(url, timeout: timeout)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
        // An answer's age is counted by this client's own clock.
        try? FileManager.default.setAttributes([.modificationDate: now()], ofItemAtPath: file.path)
        return data
    }

    /// A newer answer asked for with nobody waiting: kept when it
    /// comes, and nothing is said when it does not (the old one stays,
    /// and the next ask tries again).
    private func askBehind(_ url: URL, into file: URL, timeout: TimeInterval) {
        let name = file.lastPathComponent
        behind.begin(name) { [self] in
            Task.detached(priority: .utility) {
                _ = try? await ask(url, into: file, timeout: timeout)
                behind.ended(name)
            }
        }
    }

    /// Every ask behind an old answer that is under way, over: the
    /// tests wait on it.
    func asksBehindAreOver() async {
        for task in behind.all { await task.value }
    }

    private static func read(_ file: URL) -> (data: Data, written: Date)? {
        guard let written = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
              let data = try? Data(contentsOf: file) else { return nil }
        return (data, written)
    }

    /// FNV-1a over the URL's text, with its length: a file name that is
    /// stable across launches and says nothing.
    static func name(for url: URL) -> String {
        let text = url.absoluteString
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return String(format: "%016llx-%d.json", hash, text.utf8.count)
    }
}

/// The asks under way behind old answers, by their file's name: a
/// second look at an old answer does not ask a second time.
private final class AsksBehind: @unchecked Sendable {
    private let lock = NSLock()
    private var tasks: [String: Task<Void, Never>] = [:]

    func begin(_ name: String, _ start: () -> Task<Void, Never>) {
        lock.withLock {
            if tasks[name] == nil { tasks[name] = start() }
        }
    }

    func ended(_ name: String) {
        lock.withLock { tasks[name] = nil }
    }

    var all: [Task<Void, Never>] {
        lock.withLock { Array(tasks.values) }
    }
}
