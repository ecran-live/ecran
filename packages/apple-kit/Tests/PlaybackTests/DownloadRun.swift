import Foundation
@testable import Playback

/// One download into a temporary store, with every note kept and timed.
final class DownloadRun {
    let store: ByteStore
    let downloader: Downloader
    private let lock = NSLock()
    private var kept: [(at: Date, text: String)] = []
    private var failure: String?
    private var done = false
    private var known: Int64?
    private var heard: [(word: Downloader.Word, nothingHere: Bool)] = []

    /// `first`: places to fetch ahead of the reader, and the size of the file they were read in.
    /// `hearsWords`: somebody is there for what the server says in place of bytes.
    /// `trust`: who may answer.
    /// `before`: done once all is there and nothing was asked yet.
    init(_ url: URL, trust: Downloader.Trust? = nil, tuning: Downloader.Tuning = .init(), first: (places: [Int64], size: Int64)? = nil, hearsWords: Bool = true,
         before: (DownloadRun) -> Void = { _ in }) throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("dl-\(UUID().uuidString)", isDirectory: true)
        store = try ByteStore(directory: directory, name: "file.part")
        downloader = Downloader(url: url, trust: trust, store: store, userAgent: "EcranKit-tests", tuning: tuning)
        downloader.onNote = { [weak self] text in self?.lock.withLock { self?.kept.append((Date(), text)) } }
        downloader.onSize = { [weak self] size in self?.lock.withLock { self?.known = size } }
        downloader.onFailure = { [weak self] message in self?.lock.withLock { self?.failure = message } }
        downloader.onComplete = { [weak self] in self?.lock.withLock { self?.done = true } }
        if hearsWords { downloader.onWord = { [weak self] word, nothing in self?.lock.withLock { self?.heard.append((word, nothing)) } } }
        if let first { downloader.fetchFirst(first.places, ifSizeIs: first.size) }
        before(self)
        downloader.start()
    }

    deinit {
        downloader.stop()
        store.close(delete: true)
        try? FileManager.default.removeItem(at: store.fileURL.deletingLastPathComponent())
    }

    var notes: [(at: Date, text: String)] { lock.withLock { kept } }
    var failed: String? { lock.withLock { failure } }
    var complete: Bool { lock.withLock { done } }
    var words: [(word: Downloader.Word, nothingHere: Bool)] { lock.withLock { heard } }
    var size: Int64? { lock.withLock { known } }

    /// The first note holding `text`, waited for.
    func note(_ text: String, within seconds: TimeInterval) async -> (at: Date, text: String)? {
        var found: (at: Date, text: String)?
        _ = await until(seconds) {
            found = self.notes.first { $0.text.contains(text) }
            return found != nil
        }
        return found
    }

    func until(_ seconds: TimeInterval, _ condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        return condition()
    }

    /// What is on disk, once the whole file is local.
    func localFile() throws -> Data {
        try Data(contentsOf: store.fileURL)
    }

    /// A read through the store as mpv's callbacks make it, on a thread of
    /// its own: how long it took, and what it returned. It gives up after
    /// 20 s: bytes that never come are a failure, not a wait.
    func timedRead(at offset: Int64, count: Int) async -> (seconds: TimeInterval, bytes: Data?) {
        await withCheckedContinuation { continuation in
            Thread.detachNewThread { [store] in
                let buffer = UnsafeMutableRawPointer.allocate(byteCount: count, alignment: 16)
                defer { buffer.deallocate() }
                let began = Date(), until = began.addingTimeInterval(20)
                var got = 0
                while got < count {
                    let n = store.read(into: buffer + got, count: count - got, at: offset + Int64(got)) { Date() > until }
                    if n <= 0 { break }
                    got += n
                }
                continuation.resume(returning: (Date().timeIntervalSince(began), got == count ? Data(bytes: buffer, count: got) : nil))
            }
        }
    }
}
