import Foundation

/// The file on disk that is the buffer: a sparse file in the
/// app's `Caches`, plus the set of byte ranges that have arrived. The
/// downloader writes into it; mpv's read callbacks read from it, blocking
/// for bytes that are not local yet.
///
/// **A file larger than there is room for** is here a part at a time
/// (`keep(within:)`): what lies far behind the reader is let go of, its
/// blocks given back to the disk, and can be fetched again.
///
/// Foundation only: the laptop harness (`swift run dltest`) and the package's
/// tests run it on the Mac.
public final class ByteStore {
    /// Where the app keeps these files. Emptied at launch and after each
    /// play: tvOS may never deliver the exit.
    public static let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("bridge", isDirectory: true)

    public struct Reading {
        public var size: Int64?
        public var local: Int64
        /// Where mpv's last read ended.
        public var readerPos: Int64
        /// End of the run of local bytes that holds `readerPos`.
        public var contiguousEnd: Int64
        public var complete: Bool
        public var blockedReads: Int
        public var blockedFor: TimeInterval
        public var blockedAt: Int64?
    }

    public let fileURL: URL
    /// Called from the reader's thread, outside the lock, once per read
    /// that finds nothing local at its offset.
    public var onBlocked: ((Int64) -> Void)?

    private let fd: Int32
    private let cond = NSCondition()
    /// Sorted, disjoint, never adjacent.
    private var ranges: [Range<Int64>] = []
    private var size: Int64?
    private var local: Int64 = 0
    /// About how much of the file may be here at a time; nil: all of it.
    private var window: Int64?
    private var closed = false
    /// The download was abandoned: a read with nothing local fails instead
    /// of waiting for bytes that will never come.
    private var gaveUp = false
    private var readerPos: Int64 = 0
    private var blockedReads = 0
    private var blockedSince: Date?
    private var blockedAt: Int64?
    /// Bumped by `interruptBlocked`: a read waiting since before fails.
    private var interruptions = 0
    /// How many reads have had to wait so far: the one that waits now
    /// is known by this number.
    private var waits = 0

    public init(directory: URL, name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent(name)
        fd = open(fileURL.path, O_RDWR | O_CREAT | O_TRUNC, 0o600)
        if fd < 0 {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno),
                          userInfo: [NSLocalizedDescriptionKey: "cannot create \(fileURL.lastPathComponent): \(String(cString: strerror(errno)))"])
        }
    }

    /// Removes every file a previous run left behind.
    @discardableResult
    public static func removeAll(in directory: URL = ByteStore.directory) -> (files: Int, bytes: Int64) {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey]
        let found = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))) ?? []
        var bytes: Int64 = 0
        var files = 0
        for url in found {
            bytes += Int64((try? url.resourceValues(forKeys: keys))?.totalFileAllocatedSize ?? 0)
            if (try? fm.removeItem(at: url)) != nil { files += 1 }
        }
        return (files, bytes)
    }

    // MARK: the downloader's side

    public func setSize(_ bytes: Int64) {
        cond.lock()
        if size == nil {
            size = bytes
            _ = ftruncate(fd, bytes) // sparse: no blocks until written
        }
        cond.broadcast()
        cond.unlock()
    }

    /// Writes `data` at `offset` and wakes any reader waiting for it.
    /// Returns the `errno` of a failed write.
    public func write(_ data: Data, at offset: Int64) -> Int32? {
        var failure: Int32?
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            guard var base = raw.baseAddress else { return }
            var left = raw.count
            var at = offset
            while left > 0 {
                let n = pwrite(fd, base, left, at)
                if n < 0 {
                    if errno == EINTR { continue }
                    failure = errno
                    return
                }
                base += n
                left -= n
                at += Int64(n)
            }
        }
        if let failure { return failure }
        cond.lock()
        insert(offset..<(offset + Int64(data.count)))
        cond.broadcast()
        cond.unlock()
        return nil
    }

    /// No more bytes will come: blocked and future reads past the local
    /// bytes fail. What is local still plays.
    public func giveUp() {
        cond.lock()
        gaveUp = true
        cond.broadcast()
        cond.unlock()
    }

    public func close(delete: Bool) {
        cond.lock()
        let wasClosed = closed
        closed = true
        cond.broadcast()
        cond.unlock()
        guard !wasClosed else { return }
        Darwin.close(fd)
        if delete { try? FileManager.default.removeItem(at: fileURL) }
    }

    // MARK: a part of the file at a time

    /// The file's beginning and its end stay, whatever is let go of: what a
    /// player reads of them (the head, an index) it reads at every opening.
    var keptHead: Int64 = 16 << 20
    var keptTail: Int64 = 32 << 20
    /// The blocks of the disk's file system: less than one is not given back.
    private static let block: Int64 = 4096

    /// From here on about `bytes` of the file are here at a time.
    public func keep(within bytes: Int64) {
        cond.lock()
        window = bytes
        cond.unlock()
    }

    /// Nil: the whole file may be here.
    public var keptWithin: Int64? {
        cond.lock()
        defer { cond.unlock() }
        return window
    }

    /// Whether more may be written. Where the window is full, what lies
    /// further behind the reader than a quarter of it goes first, and what
    /// lies past a hole ahead of the reader: a jump left it there.
    ///
    /// The reader takes its bytes without the lock, from where it was when
    /// it had it: the quarter is what keeps a hole from being made under it.
    public func makesRoom() -> Bool {
        cond.lock()
        defer { cond.unlock() }
        guard let window, let size, local >= window else { return true }
        let behind = max(0, readerPos - window / 4), ahead = contiguousEnd(from: readerPos)
        for range in ranges {
            if range.lowerBound < behind { letGo(of: range.lowerBound..<min(range.upperBound, behind), size) }
            if range.upperBound > ahead { letGo(of: max(range.lowerBound, ahead)..<range.upperBound, size) }
        }
        return local < window
    }

    /// Under the lock. A file system that gives no block back keeps the
    /// bytes, and they stay counted.
    private func letGo(of range: Range<Int64>, _ size: Int64) {
        let from = (max(range.lowerBound, keptHead) + Self.block - 1) / Self.block * Self.block
        let to = min(range.upperBound, size - keptTail) / Self.block * Self.block
        guard to > from else { return }
        var hole = fpunchhole_t(fp_flags: 0, reserved: 0, fp_offset: from, fp_length: to - from)
        guard fcntl(fd, F_PUNCHHOLE, &hole) == 0 else { return }
        ranges = ranges.flatMap { range -> [Range<Int64>] in
            guard range.lowerBound < to, range.upperBound > from else { return [range] }
            return [range.lowerBound..<max(range.lowerBound, from), min(to, range.upperBound)..<range.upperBound].filter { !$0.isEmpty }
        }
        local = ranges.reduce(0) { $0 + Int64($1.count) }
    }

    // MARK: the reader's side (mpv's stream thread)

    /// `read(2)` semantics in blocking mode: up to `count` bytes at
    /// `offset`, fewer if fewer are local, 0 at the end of the file, -1 on
    /// cancel or failure. Blocks only when nothing is local at `offset`.
    /// `isCancelled` is read under the store's lock: set the flag through
    /// `signal` so a waiting read cannot miss it.
    public func read(into buffer: UnsafeMutableRawPointer, count: Int, at offset: Int64, isCancelled: () -> Bool) -> Int {
        var announced = false
        cond.lock()
        let interruptionsAtEntry = interruptions
        func leave() {
            if announced {
                blockedReads -= 1
                if blockedReads == 0 {
                    blockedSince = nil
                    blockedAt = nil
                }
            }
            cond.unlock()
        }
        while true {
            if closed || isCancelled() {
                leave()
                return -1
            }
            if let size, offset >= size {
                leave()
                return 0
            }
            let available = contiguousEnd(from: offset) - offset
            if available > 0 {
                let want = Int(min(Int64(count), available))
                readerPos = offset + Int64(want)
                leave()
                var done = 0
                while done < want {
                    let n = pread(fd, buffer + done, want - done, offset + Int64(done))
                    if n < 0 {
                        if errno == EINTR { continue }
                        return -1
                    }
                    if n == 0 { break }
                    done += n
                }
                return done
            }
            if gaveUp || interruptions != interruptionsAtEntry {
                leave()
                return -1
            }
            if !announced {
                announced = true
                waits += 1
                blockedReads += 1
                if blockedSince == nil { blockedSince = Date() }
                blockedAt = offset
                readerPos = offset
                // Tell the downloader outside the lock, then look again:
                // the bytes may have landed meanwhile.
                cond.unlock()
                onBlocked?(offset)
                cond.lock()
                continue
            }
            // The timeout is a belt: every state change broadcasts.
            cond.wait(until: Date().addingTimeInterval(1))
        }
    }

    // MARK: a reader beside the player (the pictures over the bar's knob)

    /// Up to `count` bytes at `offset`, of what is local now: fewer if
    /// fewer are, 0 at the end of the file, -1 where nothing is local
    /// at `offset` (or the store is closed). It never waits and it
    /// leaves no trace: the downloader is not told, and where the
    /// player reads stays where it was, so a look at another place of
    /// the file neither steers the download nor counts as a blocked
    /// read. The bytes are read under the lock: a store closed
    /// meanwhile is closed after this, not under it.
    public func peek(into buffer: UnsafeMutableRawPointer, count: Int, at offset: Int64) -> Int {
        cond.lock()
        defer { cond.unlock() }
        guard !closed, offset >= 0, count > 0 else { return -1 }
        if let size, offset >= size { return 0 }
        let available = contiguousEnd(from: offset) - offset
        guard available > 0 else { return -1 }
        let want = Int(min(Int64(count), available))
        var done = 0
        while done < want {
            let n = pread(fd, buffer + done, want - done, offset + Int64(done))
            if n < 0 {
                if errno == EINTR { continue }
                return -1
            }
            if n == 0 { break }
            done += n
        }
        return done
    }

    /// The file's size, once the first answer gave it.
    public var knownSize: Int64? {
        cond.lock()
        defer { cond.unlock() }
        return size
    }

    /// Fails the reads that are waiting right now, and only those. mpv
    /// does not act on a seek while its demuxer sits in a read: without
    /// this, a seek back to local video would wait for the link.
    ///
    /// **Only the read that `read` names** (`blockedRead`, asked when
    /// the seek was ordered). By the time this is called that read may
    /// have got its bytes, the seek may be done, and the read that
    /// waits now may be the first one at the new place: failing that
    /// one tells mpv that the file is broken there ("Corrupt file
    /// detected. Trying to resync"), it skips to the next cluster it
    /// finds, and where there is none before the end of the file the
    /// play is over (seen on an Apple TV, after many
    /// quick presses of the right arrow). True if a read was failed.
    @discardableResult
    public func interruptBlocked(ifStill read: Int) -> Bool {
        cond.lock()
        defer { cond.unlock() }
        guard blockedReads > 0, waits == read else { return false }
        interruptions += 1
        cond.broadcast()
        return true
    }

    /// The read that waits now, by its number; nil: none does.
    public var blockedRead: Int? {
        cond.lock()
        defer { cond.unlock() }
        return blockedReads > 0 ? waits : nil
    }

    /// Runs `body` under the lock and wakes every waiting read.
    public func signal(_ body: () -> Void) {
        cond.lock()
        body()
        cond.broadcast()
        cond.unlock()
    }

    // MARK: queries

    public func reading() -> Reading {
        cond.lock()
        defer { cond.unlock() }
        return Reading(size: size, local: local, readerPos: readerPos,
                       contiguousEnd: contiguousEnd(from: readerPos),
                       complete: isComplete,
                       blockedReads: blockedReads,
                       blockedFor: blockedSince.map { Date().timeIntervalSince($0) } ?? 0,
                       blockedAt: blockedAt)
    }

    public var readBlocked: Bool {
        cond.lock()
        defer { cond.unlock() }
        return blockedReads > 0
    }

    public func has(_ offset: Int64) -> Bool {
        cond.lock()
        defer { cond.unlock() }
        return contiguousEnd(from: offset) > offset
    }

    /// End of the run of local bytes that holds `offset`; `offset` itself
    /// when that byte is not local.
    public func localEnd(from offset: Int64) -> Int64 {
        cond.lock()
        defer { cond.unlock() }
        return contiguousEnd(from: offset)
    }

    /// The first missing stretch at or after `offset`. Needs the size.
    public func firstGap(atOrAfter offset: Int64) -> Range<Int64>? {
        cond.lock()
        defer { cond.unlock() }
        guard let size else { return nil }
        var pos = max(0, offset)
        for r in ranges {
            if r.upperBound <= pos { continue }
            if r.lowerBound > pos { return pos..<min(r.lowerBound, size) }
            pos = r.upperBound
        }
        return pos < size ? pos..<size : nil
    }

    /// The first stretch of local bytes, for the old-bytes probe.
    public var firstLocal: Range<Int64>? {
        cond.lock()
        defer { cond.unlock() }
        return ranges.first
    }

    // MARK: under the lock

    private var isComplete: Bool {
        guard let size else { return false }
        return size == 0 || (ranges.count == 1 && ranges[0].lowerBound == 0 && ranges[0].upperBound >= size)
    }

    private func contiguousEnd(from offset: Int64) -> Int64 {
        for r in ranges {
            if r.lowerBound > offset { break }
            if r.upperBound > offset { return r.upperBound }
        }
        return offset
    }

    private func insert(_ new: Range<Int64>) {
        guard !new.isEmpty else { return }
        // The common case: the next piece of the stretch being downloaded.
        if let i = ranges.lastIndex(where: { $0.upperBound == new.lowerBound }),
           i + 1 == ranges.count || ranges[i + 1].lowerBound > new.upperBound {
            ranges[i] = ranges[i].lowerBound..<new.upperBound
            local += Int64(new.count)
            return
        }
        var lo = new.lowerBound
        var hi = new.upperBound
        var out: [Range<Int64>] = []
        out.reserveCapacity(ranges.count + 1)
        var placed = false
        for r in ranges {
            if r.upperBound < lo {
                out.append(r)
            } else if r.lowerBound > hi {
                if !placed {
                    out.append(lo..<hi)
                    placed = true
                }
                out.append(r)
            } else {
                lo = min(lo, r.lowerBound)
                hi = max(hi, r.upperBound)
            }
        }
        if !placed { out.append(lo..<hi) }
        ranges = out
        local = ranges.reduce(0) { $0 + Int64($1.count) }
    }
}
