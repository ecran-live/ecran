import Foundation
@testable import Playback
import Testing

/// A file larger than there is room for, fetched a part at a time, against
/// the imitation link.
@Suite(.enabled(if: Badlink.available, "needs python3 and packages/apple-kit/Tests/Tools/badlink.py"))
struct DownloaderWindowTests {
    private static let mega = 1 << 20
    private let file = testBytes(48 << 20)

    /// 48 MB through a part of 12: its head and its end are small here.
    private func windowed(_ link: Badlink, first: (places: [Int64], size: Int64)? = nil) throws -> DownloadRun {
        // Said before the first byte: on this link more than the part is
        // here within 50 ms, and what lies unread ahead is not let go of.
        try DownloadRun(link.url("film.bin"), first: first) { run in
            run.store.keptHead = Int64(Self.mega)
            run.store.keptTail = Int64(Self.mega)
            run.downloader.keep(within: Int64(12 * Self.mega))
        }
    }

    private func reads(_ run: DownloadRun, _ range: Range<Int>) async -> Bool {
        var at = range.lowerBound
        while at < range.upperBound {
            let count = min(512 << 10, range.upperBound - at)
            guard let bytes = await run.timedRead(at: Int64(at), count: count).bytes, bytes == file[at..<(at + count)] else { return false }
            // The part, and one piece as the system hands it over: 2.5 MB of
            // it at once were seen, on a machine with other work.
            #expect(run.store.reading().local <= Int64(17 * Self.mega))
            at += count
        }
        return true
    }

    @Test func aFileLargerThanItsPartIsReadWhole() async throws {
        let link = try await Badlink(mbps: 2000, files: ["film.bin": file])
        defer { link.stop() }
        let run = try windowed(link)
        #expect(await run.until(5) { run.downloader.snapshot().resting })
        // At rest nothing is asked: no connection is held open, and none is tried.
        let opened = run.downloader.snapshot().connections
        try await Task.sleep(nanoseconds: 1_200_000_000)
        #expect(run.downloader.snapshot().connections == opened && run.downloader.snapshot().downloadPos == nil)
        // It goes on by itself before the reader wants for anything: less
        // than 4.5 MB are left unread, whatever the last piece added.
        #expect(await reads(run, 0..<(11 * Self.mega)))
        #expect(await run.note("there is room for more", within: 2) != nil)
        #expect(!run.notes.contains { $0.text.contains("needs byte") })
        #expect(await reads(run, (11 * Self.mega)..<file.count))
        #expect(run.failed == nil && !run.complete && run.downloader.snapshot().hangs == 0)
        // At the end there is nothing ahead to fetch, and the beginning is not fetched again.
        #expect(await run.until(3) { run.downloader.snapshot().resting })
        #expect(run.store.firstGap(atOrAfter: 0)?.lowerBound == Int64(Self.mega))
    }

    @Test func aJumpIsFetchedWhereverItGoes() async throws {
        let link = try await Badlink(mbps: 2000, files: ["film.bin": file])
        defer { link.stop() }
        let run = try windowed(link)
        #expect(await reads(run, 0..<(6 * Self.mega)))
        #expect(await run.until(5) { run.downloader.snapshot().resting })
        // Ahead, past what is here; then back, to what was let go of.
        #expect(await reads(run, (30 * Self.mega)..<(40 * Self.mega)))
        #expect(await reads(run, (3 * Self.mega)..<(9 * Self.mega)))
        run.downloader.readerMoved()
        #expect(await reads(run, (9 * Self.mega)..<(14 * Self.mega)))
        #expect(run.failed == nil)
    }

    /// What was fetched ahead of the reader, its index and the place it is
    /// taken up from, is there when the reader comes, however full it is.
    @Test func whatWasFetchedAheadIsNotLetGoOfBeforeItIsRead() async throws {
        let link = try await Badlink(mbps: 2000, files: ["film.bin": file])
        defer { link.stop() }
        let place = Int64(20 * Self.mega)
        let run = try windowed(link, first: ([place], Int64(file.count)))
        #expect(await run.until(5) { run.downloader.snapshot().resting })
        #expect(run.store.has(place) && run.store.has(0))
        let opened = run.downloader.snapshot().connections
        #expect(await reads(run, Int(place)..<(Int(place) + Self.mega)))
        #expect(run.downloader.snapshot().connections == opened)
        run.downloader.readerMoved()
        #expect(await reads(run, Int(place)..<file.count))
    }
}
