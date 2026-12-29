import Foundation
@testable import Playback
import Testing

@Suite struct ByteStoreTests {
    private func makeStore(size: Int64? = nil) throws -> ByteStore {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("store-\(UUID().uuidString)", isDirectory: true)
        let store = try ByteStore(directory: directory, name: "file.part")
        if let size { store.setSize(size) }
        return store
    }

    private func discard(_ store: ByteStore) {
        store.close(delete: true)
        try? FileManager.default.removeItem(at: store.fileURL.deletingLastPathComponent())
    }

    private func read(_ store: ByteStore, at offset: Int64, count: Int, isCancelled: () -> Bool = { false }) -> (n: Int, data: Data) {
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: count, alignment: 16)
        defer { buffer.deallocate() }
        let n = store.read(into: buffer, count: count, at: offset, isCancelled: isCancelled)
        return (n, n > 0 ? Data(bytes: buffer, count: n) : Data())
    }

    /// A read that may wait, made as the player makes it: on a thread of its
    /// own. One made in a task holds a thread of Swift's own for as long as
    /// it waits, and on a machine of few cores the tests that wait together
    /// then leave none for what would end their waiting.
    private func waitingRead(_ store: ByteStore, at offset: Int64, count: Int,
                             isCancelled: @escaping @Sendable () -> Bool = { false }) async -> (n: Int, data: Data) {
        await withCheckedContinuation { continuation in
            Thread.detachNewThread {
                continuation.resume(returning: self.read(store, at: offset, count: count, isCancelled: isCancelled))
            }
        }
    }

    @Test func piecesThatTouchBecomeOneStretchAndTheGapsAreNamed() throws {
        let store = try makeStore(size: 1000)
        defer { discard(store) }
        #expect(store.firstGap(atOrAfter: 0) == 0..<1000)
        #expect(store.write(Data(repeating: 1, count: 100), at: 0) == nil)
        #expect(store.write(Data(repeating: 2, count: 100), at: 300) == nil)
        #expect(store.write(Data(repeating: 3, count: 100), at: 100) == nil)
        #expect(store.firstLocal == 0..<200)
        #expect(store.firstGap(atOrAfter: 0) == 200..<300)
        #expect(store.firstGap(atOrAfter: 350) == 400..<1000)
        #expect(store.has(199) && !store.has(200) && store.has(300))
        #expect(store.localEnd(from: 50) == 200)
        #expect(store.localEnd(from: 250) == 250)
        #expect(store.write(Data(repeating: 4, count: 100), at: 200) == nil)
        #expect(store.firstLocal == 0..<400)
        #expect(store.reading().local == 400)
        #expect(!store.reading().complete)
        #expect(store.write(Data(repeating: 5, count: 600), at: 400) == nil)
        #expect(store.reading().complete)
        #expect(store.firstGap(atOrAfter: 0) == nil)
    }

    @Test func aPieceWrittenTwiceIsCountedOnce() throws {
        let store = try makeStore(size: 1000)
        defer { discard(store) }
        _ = store.write(Data(repeating: 1, count: 300), at: 100)
        _ = store.write(Data(repeating: 1, count: 300), at: 200)
        #expect(store.reading().local == 400)
        #expect(store.firstLocal == 100..<500)
    }

    @Test func aReadReturnsWhatIsLocalAndZeroAtTheEnd() throws {
        let store = try makeStore(size: 300)
        defer { discard(store) }
        let bytes = testBytes(300)
        _ = store.write(bytes.prefix(200), at: 0)
        let short = read(store, at: 150, count: 100)
        #expect(short.n == 50)
        #expect(short.data == bytes[150..<200])
        #expect(store.reading().readerPos == 200)
        #expect(read(store, at: 300, count: 10).n == 0)
    }

    @Test func aReadWaitsForItsBytesAndSaysSoOnce() async throws {
        let store = try makeStore(size: 1000)
        defer { discard(store) }
        let blocked = Blocked()
        store.onBlocked = { blocked.add($0) }
        let bytes = testBytes(100)
        async let waiting: (n: Int, data: Data) = waitingRead(store, at: 500, count: 100)
        while !store.readBlocked { try await Task.sleep(nanoseconds: 5_000_000) }
        #expect(store.reading().blockedAt == 500)
        _ = store.write(bytes, at: 500)
        let got = await waiting
        #expect(got.n == 100)
        #expect(got.data == bytes)
        #expect(blocked.offsets == [500])
        #expect(!store.readBlocked)
    }

    @Test func aSeekFailsTheReadsThatWaitAndOnlyThose() async throws {
        let store = try makeStore(size: 1000)
        defer { discard(store) }
        async let waiting: Int = waitingRead(store, at: 500, count: 10).n
        while !store.readBlocked { try await Task.sleep(nanoseconds: 5_000_000) }
        let stuck = try #require(store.blockedRead)
        #expect(store.interruptBlocked(ifStill: stuck))
        #expect(await waiting == -1)
        #expect(store.blockedRead == nil)
        // A read that comes after the interruption waits like any other.
        _ = store.write(Data(repeating: 7, count: 10), at: 0)
        #expect(read(store, at: 0, count: 10).n == 10)
    }

    @Test func aSeekDoesNotFailAReadThatBeganAfterIt() async throws {
        let store = try makeStore(size: 1000)
        defer { discard(store) }
        // A read waits when the seek is ordered,
        async let first: Int = waitingRead(store, at: 500, count: 10).n
        while !store.readBlocked { try await Task.sleep(nanoseconds: 5_000_000) }
        let stuck = try #require(store.blockedRead)
        // gets its bytes before anything is interrupted,
        _ = store.write(Data(repeating: 7, count: 10), at: 500)
        #expect(await first == 10)
        // and the read that waits by then is the player's first at the new place.
        async let second: Int = waitingRead(store, at: 800, count: 10).n
        while !store.readBlocked { try await Task.sleep(nanoseconds: 5_000_000) }
        #expect(store.blockedRead != stuck)
        #expect(!store.interruptBlocked(ifStill: stuck), "that one is not the seek's to fail")
        _ = store.write(Data(repeating: 9, count: 10), at: 800)
        #expect(await second == 10)
        // With nothing waiting, nothing is failed.
        #expect(!store.interruptBlocked(ifStill: stuck))
    }

    @Test func givingUpFailsAWaitingReadButLocalBytesStillPlay() async throws {
        let store = try makeStore(size: 1000)
        defer { discard(store) }
        _ = store.write(Data(repeating: 7, count: 10), at: 0)
        async let waiting: Int = waitingRead(store, at: 500, count: 10).n
        while !store.readBlocked { try await Task.sleep(nanoseconds: 5_000_000) }
        store.giveUp()
        #expect(await waiting == -1)
        #expect(read(store, at: 0, count: 10).n == 10)
        #expect(read(store, at: 600, count: 10).n == -1)
    }

    @Test func aCancelledReadReturnsAtOnce() async throws {
        let store = try makeStore(size: 1000)
        defer { discard(store) }
        let flag = Flag()
        async let waiting: Int = waitingRead(store, at: 500, count: 10) { flag.isSet }.n
        while !store.readBlocked { try await Task.sleep(nanoseconds: 5_000_000) }
        store.signal { flag.set() }
        #expect(await waiting == -1)
    }

    /// The reader of the pictures over the knob looks at places the
    /// player is not at: it gets what is there and never waits.
    @Test func aPeekReadsWhatIsLocalNeverWaitsAndLeavesNoTrace() throws {
        let store = try makeStore(size: 1000)
        defer { discard(store) }
        let blocked = Blocked()
        store.onBlocked = { blocked.add($0) }
        #expect(store.write(Data(repeating: 7, count: 100), at: 300) == nil)
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: 400, alignment: 16)
        defer { buffer.deallocate() }
        // Nothing local there: said at once, and the downloader is not told.
        #expect(store.peek(into: buffer, count: 400, at: 0) == -1)
        #expect(store.peek(into: buffer, count: 400, at: 400) == -1)
        // What is local, and no more than that.
        #expect(store.peek(into: buffer, count: 400, at: 350) == 50)
        #expect(Data(bytes: buffer, count: 50) == Data(repeating: 7, count: 50))
        #expect(store.peek(into: buffer, count: 10, at: 300) == 10)
        // The end of the file is the end, not a gap.
        #expect(store.peek(into: buffer, count: 400, at: 1000) == 0)
        #expect(store.knownSize == 1000)
        #expect(blocked.offsets.isEmpty)
        #expect(!store.readBlocked && store.reading().readerPos == 0)
        // A closed store gives nothing.
        store.close(delete: false)
        #expect(store.peek(into: buffer, count: 10, at: 300) == -1)
    }

    @Test func cleanupRemovesWhatAKilledPlayLeftBehind() throws {
        let store = try makeStore(size: 4096)
        _ = store.write(Data(repeating: 1, count: 4096), at: 0)
        let directory = store.fileURL.deletingLastPathComponent()
        store.close(delete: false)
        let removed = ByteStore.removeAll(in: directory)
        #expect(removed.files == 1)
        #expect(removed.bytes >= 4096)
        #expect((try? FileManager.default.contentsOfDirectory(atPath: directory.path))?.isEmpty == true)
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: a part of the file at a time

    /// What is here, or nothing: never a wait for what was let go of.
    private func here(_ store: ByteStore, at offset: Int64, count: Int) -> (n: Int, data: Data) {
        store.has(offset) ? read(store, at: offset, count: count) : (-1, Data())
    }

    private func onDisk(_ store: ByteStore) -> Int64 {
        var of = stat()
        _ = stat(store.fileURL.path, &of)
        return Int64(of.st_blocks) * 512
    }

    /// The bytes far behind the reader go, from the disk too; its own place
    /// with what is just behind it, the file's head and its end stay.
    @Test func whatLiesFarBehindTheReaderIsLetGoOf() throws {
        let mega: Int64 = 1 << 20, file = testBytes(Int(40 * mega)), store = try makeStore(size: 40 * mega)
        defer { discard(store) }
        store.keptHead = mega
        store.keptTail = 2 * mega
        store.keep(within: 16 * mega)
        #expect(store.keptWithin == 16 * mega && store.makesRoom())
        #expect(store.write(file[0..<Int(20 * mega)], at: 0) == nil && store.write(file[Int(38 * mega)...], at: 38 * mega) == nil)
        // Nobody has read: nothing lies behind.
        #expect(!store.makesRoom() && store.reading().local == 22 * mega)
        #expect(here(store, at: 12 * mega, count: 1000).n == 1000)
        #expect(store.makesRoom())
        // A quarter of the window stays behind the reader, to a block.
        let from = (12 * mega + 1000 - 4 * mega + 4095) / 4096 * 4096 - 4096
        #expect(store.has(mega - 1) && !store.has(mega) && !store.has(from - 1) && store.has(from) && store.has(38 * mega))
        #expect(store.reading().local == mega + 20 * mega - from + 2 * mega)
        #expect(onDisk(store) <= store.reading().local + mega)
        #expect(here(store, at: from, count: 5000).data == file[Int(from)..<Int(from) + 5000])
        #expect(here(store, at: 0, count: 5000).data == file[0..<5000])
        // What was let go of is a gap like any other, and is filled again.
        #expect(store.firstGap(atOrAfter: 0) == mega..<from && !store.reading().complete)
        #expect(store.write(file[Int(mega)..<Int(from)], at: mega) == nil)
        #expect(here(store, at: 5 * mega, count: 5000).data == file[Int(5 * mega)..<Int(5 * mega) + 5000])
    }

    /// A jump back leaves a stretch far ahead, past a hole: it goes too.
    @Test func whatAJumpLeftAheadIsLetGoOf() throws {
        let mega: Int64 = 1 << 20, store = try makeStore(size: 100 * mega)
        defer { discard(store) }
        store.keptHead = mega
        store.keptTail = mega
        store.keep(within: 16 * mega)
        #expect(store.write(Data(count: Int(17 * mega)), at: 60 * mega) == nil && store.write(Data(count: Int(2 * mega)), at: 10 * mega) == nil)
        #expect(here(store, at: 10 * mega, count: 1000).n == 1000)
        #expect(store.makesRoom())
        #expect(store.has(10 * mega) && store.has(12 * mega - 1) && !store.has(60 * mega) && !store.has(77 * mega - 1))
        #expect(store.reading().local == 2 * mega)
    }

    @Test func aFileThatFitsIsLetGoOfNowhere() throws {
        let store = try makeStore(size: 50 << 20)
        defer { discard(store) }
        #expect(store.write(Data(count: 40 << 20), at: 0) == nil)
        #expect(here(store, at: 39 << 20, count: 1000).n == 1000)
        #expect(store.keptWithin == nil && store.makesRoom() && store.reading().local == 40 << 20)
    }

    @Test func thePartThatIsKeptIsWhatMayBeUsed() {
        let floor = DiskBudget.floorBytes
        #expect(DiskBudget(free: floor + 20_000_000_000, total: 0).window == 20_000_000_000)
        #expect(DiskBudget(free: floor + 1, total: 0).window == 1_000_000_000)
        #expect(DiskBudget(free: 1_200_000_000, total: 0).window == 600_000_000)
        #expect(DiskBudget(free: 400_000_000, total: 0).window == nil)
    }
}

private final class Blocked: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [Int64] = []
    var offsets: [Int64] { lock.withLock { kept } }
    func add(_ offset: Int64) { lock.withLock { kept.append(offset) } }
}

private final class Flag: @unchecked Sendable {
    private var value = false
    /// Read and set under the store's lock, as the bridge does.
    var isSet: Bool { value }
    func set() { value = true }
}
