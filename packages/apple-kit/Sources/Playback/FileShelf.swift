import Foundation

/// The shelf: at most one file kept on the device beyond the play that
/// asked for it, so that the play which follows starts from local bytes:
/// the next episode, fetched while the one before it played, or the
/// file of a play that was left in the middle, for when it is taken up
/// again.
///
/// - A play that starts **takes** the file by its key and owns it from
///   there, download and all. A play of anything else drops it.
/// - A file is fetched onto the shelf only by a play whose own file is
///   whole, so there is still one connection at a time.
/// - A play that is left **keeps** its own file here as it is: what
///   was there (the next episode) gives way, and a download that is
///   not over goes on, the one connection there is.
/// - **Both must fit**: once the kept file's size is known
///   it is held against what is free at that moment, less the floor. The
///   file that plays is on the disk by then, so what is free already
///   leaves it out. A file that does not fit is dropped, and its play
///   starts from the network like any other.
/// - A download that fails for good is dropped too.
/// - The cleanup at launch removes a kept file like any other
///   (`ByteStore.removeAll`): nothing outlives the app.
///
/// Safe from any thread.
public final class FileShelf {
    private let lock = NSLock()
    private var kept: KeptFile?

    public init() {}

    /// Starts fetching a file onto the shelf, in place of whatever was
    /// there. `budget` is asked once, when the file's size is known; nil
    /// from it (the volume cannot be read) lets the file stay. `onNote`
    /// gets every note of the download and what became of the file, from
    /// the downloader's queue.
    public func fetch(key: AnyHashable, url: URL, trust: Downloader.Trust? = nil, userAgent: String, directory: URL = ByteStore.directory,
                      tuning: Downloader.Tuning = .init(), budget: @escaping () -> DiskBudget?,
                      onNote: @escaping (String) -> Void) {
        let file: KeptFile
        do {
            file = try KeptFile(key: key, url: url, trust: trust, userAgent: userAgent, directory: directory, tuning: tuning)
        } catch {
            onNote("cannot be kept on this Apple TV: \(error.localizedDescription)")
            return
        }
        file.downloader.onNote = onNote
        file.downloader.onSize = { [weak self, weak file] size in
            guard let self, let file, let budget = budget(), !budget.holds(size), self.remove(file) else { return }
            onNote(String(format: "does not fit beside the file that plays: %.2f GB against a budget of %.2f GB; removed",
                          Double(size) / 1e9, Double(budget.budget) / 1e9))
        }
        file.downloader.onFailure = { [weak self, weak file] message in
            guard let self, let file, self.remove(file) else { return }
            onNote("could not be kept ready: \(message); removed")
        }
        let old = lock.withLock { () -> KeptFile? in
            let old = kept
            kept = file
            return old
        }
        old?.discard()
        file.downloader.start()
    }

    /// Puts the file of a play that is over on the shelf, in place of
    /// whatever was there: its store as it is and its download, which
    /// goes on if it is not over. Nobody hears the download from here
    /// until a play takes the file. False, and the file is removed,
    /// when there is nothing to keep: no byte of it has come, or its
    /// download has failed (one that fails later is removed then).
    @discardableResult
    public func keep(key: AnyHashable, store: ByteStore, downloader: Downloader) -> Bool {
        let file = KeptFile(key: key, store: store, downloader: downloader)
        let old = lock.withLock { () -> KeptFile? in
            let old = kept
            kept = file
            return old
        }
        old?.discard()
        // On the shelf first, heard second: a failure in between finds
        // the file there to remove.
        let state = downloader.handOver(onNote: nil, onSize: nil, onFailure: { [weak self, weak file] _ in
            guard let self, let file else { return }
            _ = self.remove(file)
        }, onComplete: nil)
        guard state.failure == nil, state.local > 0 else {
            _ = remove(file)
            return false
        }
        return true
    }

    /// The kept file, if it is this one: the caller owns it from here,
    /// and its download goes on. Anything else on the shelf is dropped.
    public func take(_ key: AnyHashable) -> KeptFile? {
        let file = lock.withLock { () -> KeptFile? in
            let file = kept
            kept = nil
            return file
        }
        guard let file else { return nil }
        guard file.key == key else {
            file.discard()
            return nil
        }
        return file
    }

    /// Removes the kept file if it is this one. False when it was not there.
    @discardableResult
    public func drop(_ key: AnyHashable) -> Bool {
        let file = lock.withLock { () -> KeptFile? in
            guard let file = kept, file.key == key else { return nil }
            kept = nil
            return file
        }
        file?.discard()
        return file != nil
    }

    /// How much of this file is on the shelf; nil when it is not there.
    public func progress(of key: AnyHashable) -> (local: Int64, size: Int64?, complete: Bool)? {
        let file = lock.withLock { kept?.key == key ? kept : nil }
        return file?.progress
    }

    /// Whether anything is kept.
    public var isEmpty: Bool {
        lock.withLock { kept == nil }
    }

    /// Takes this very file off the shelf and discards it. False when
    /// somebody took it first: it is theirs now.
    private func remove(_ file: KeptFile) -> Bool {
        let mine = lock.withLock { () -> Bool in
            guard kept === file else { return false }
            kept = nil
            return true
        }
        if mine { file.discard() }
        return mine
    }
}
