import Foundation

/// A file on the device without a play that reads it: fetched ahead of
/// its play (the current file whole, then the next
/// one), or left behind by a play that was left in the middle. The
/// store it is in and the downloader that fills it; whoever holds it
/// owns both.
public final class KeptFile {
    /// Which file it is, in its owner's words: never its address, which
    /// the server changes from one list to the next.
    public let key: AnyHashable
    public let store: ByteStore
    public let downloader: Downloader

    init(key: AnyHashable, url: URL, trust: Downloader.Trust?, userAgent: String, directory: URL, tuning: Downloader.Tuning) throws {
        self.key = key
        store = try ByteStore(directory: directory, name: "\(UUID().uuidString).part")
        downloader = Downloader(url: url, trust: trust, store: store, userAgent: userAgent, tuning: tuning)
    }

    /// A file a play already has, with its download as it is.
    init(key: AnyHashable, store: ByteStore, downloader: Downloader) {
        self.key = key
        self.store = store
        self.downloader = downloader
    }

    /// How much of it is on the device.
    public var progress: (local: Int64, size: Int64?, complete: Bool) {
        let reading = store.reading()
        return (reading.local, reading.size, reading.complete)
    }

    /// Stops the download and removes the file. The store is closed from
    /// the downloader's own queue, after its last write.
    func discard() {
        downloader.stop { [store] in store.close(delete: true) }
    }
}
