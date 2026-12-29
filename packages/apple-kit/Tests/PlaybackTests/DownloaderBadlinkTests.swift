import Foundation
@testable import Playback
import Testing

/// The downloader against the imitation bad link, with the thresholds
/// it ships with (a hang is < 64 KB in 5 s). These are the checks
/// `swift run dltest` was run for by hand; every one ends with the
/// local file compared byte for byte.
///
/// Each takes 10 to 25 s of wall clock (the thresholds are real); they
/// run side by side. `ECRAN_SKIP_BADLINK=1 swift test` leaves them out.
@Suite(.enabled(if: Badlink.available, "needs python3 and packages/apple-kit/Tests/Tools/badlink.py"))
struct DownloaderBadlinkTests {
    /// 16 Mb/s is 2 MB a second: a fault a second or two in finds the
    /// download under way.
    private static let mbps = 16.0
    /// The pass condition: every hang noticed within W + 1.
    private static let noticedWithin = 6.0

    @Test func aFileArrivesWholeOverOneConnection() async throws {
        let file = testBytes(8_000_000)
        let link = try await Badlink(mbps: 400, files: ["file.bin": file])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(20) { run.complete })
        #expect(try run.localFile() == file)
        let end = run.downloader.snapshot()
        #expect(end.connections == 1 && end.hangs == 0 && end.waitingOn == "nothing")
        // How long the server took to answer is known once a request has finished.
        let answered = try #require(end.answeredInMs)
        #expect(answered > 0 && answered < 2_000)
    }

    @Test func theDownloadFollowsTheReaderToTheTailAndToAJump() async throws {
        let file = testBytes(24_000_000)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(5) { run.size != nil })
        // An index at the tail: 12 s away in file order.
        let tail = await run.timedRead(at: 24_000_000 - 256_000, count: 256_000)
        #expect(tail.bytes == file.suffix(256_000))
        #expect(tail.seconds < 3)
        // A seek past the downloaded part.
        let jump = await run.timedRead(at: 14_400_000, count: 64_000)
        #expect(jump.bytes == file[14_400_000..<14_464_000])
        #expect(jump.seconds < 3)
        #expect(run.notes.contains { $0.text.contains("re-plan: mpv needs byte 23744000") })
        // The rest still arrives: the gaps behind the reader are closed.
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
    }

    /// What the file's last play read first (its index at the tail,
    /// the place it was taken up from) is fetched right after the
    /// head, before anybody reads; the reads then wait for nothing,
    /// and move no connection.
    @Test func whatTheLastPlayReadFirstIsFetchedAheadOfTheReader() async throws {
        let file = testBytes(24_000_000)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file])
        defer { link.stop() }
        var tuning = Downloader.Tuning()
        tuning.headBytes = 1_000_000
        let run = try DownloadRun(link.url("file.bin"), tuning: tuning, first: ([23_744_000, 14_400_000], 24_000_000))
        // The head, then the index, then the place: three requests, in that order.
        #expect(await run.note("open #3 bytes 14400000–23743999", within: 6) != nil)
        let opened = run.notes.map(\.text).filter { $0.hasPrefix("dl: open") }
        #expect(opened.count == 3)
        #expect(opened.first == "dl: open #1 from byte 0 (start)")
        #expect(opened.dropFirst().first?.hasPrefix("dl: open #2 bytes 23744000–23999999 (the head is local") == true)
        #expect(run.notes.contains { $0.text.contains("ahead of the reader: after the file's head, from byte 23744000, then from byte 14400000") })
        // An opening as mpv makes it: the head, the index at the tail, the place.
        #expect(await run.until(5) { run.store.localEnd(from: 14_400_000) >= 14_464_000 })
        let head = await run.timedRead(at: 0, count: 64_000)
        let tail = await run.timedRead(at: 23_744_000, count: 256_000)
        let place = await run.timedRead(at: 14_400_000, count: 64_000)
        #expect(head.bytes == file.prefix(64_000) && tail.bytes == file.suffix(256_000) && place.bytes == file[14_400_000..<14_464_000])
        #expect(head.seconds < 0.2 && tail.seconds < 0.2 && place.seconds < 0.2)
        #expect(!run.notes.contains { $0.text.contains("re-plan") })
        // The reader has settled there: the download is where it reads already, and nothing moves.
        run.downloader.readerMoved()
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(!run.notes.contains { $0.text.contains("re-plan") })
        // The rest still arrives, byte for byte.
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
        #expect(run.downloader.snapshot().hangs == 0)
    }

    @Test func aFileOfAnotherSizeThanTheOneRememberedHasNothingFetchedAhead() async throws {
        let file = testBytes(8_000_000)
        let link = try await Badlink(mbps: 400, files: ["file.bin": file])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"), first: ([7_744_000, 4_000_000], 9_000_000))
        #expect(await run.until(20) { run.complete })
        #expect(try run.localFile() == file)
        #expect(run.notes.contains { $0.text.contains("nothing is fetched ahead of the reader: the file is 8000000 bytes, the one remembered was 9000000") })
        #expect(run.downloader.snapshot().connections == 1)
    }

    /// The reader overrules the guess: a read that blocks somewhere
    /// else is served first, and the reader's own place is what the
    /// download follows once it has settled.
    @Test func aReadElsewhereComesBeforeWhatWasAskedForAhead() async throws {
        let file = testBytes(24_000_000)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file])
        defer { link.stop() }
        var tuning = Downloader.Tuning()
        tuning.headBytes = 1_000_000
        let run = try DownloadRun(link.url("file.bin"), tuning: tuning, first: ([23_744_000, 14_400_000], 24_000_000))
        var wanted: [Int64] = []
        let lock = NSLock()
        run.downloader.onWanted = { byte in lock.withLock { wanted.append(byte) } }
        #expect(await run.note("open #3 bytes 14400000", within: 6) != nil)
        // The play is taken up somewhere else than remembered.
        let elsewhere = await run.timedRead(at: 6_000_000, count: 64_000)
        #expect(elsewhere.bytes == file[6_000_000..<6_064_000])
        #expect(elsewhere.seconds < 3)
        #expect(run.notes.contains { $0.text.contains("re-plan: mpv needs byte 6000000") })
        // One read may block more than once, where its bytes come in pieces.
        let asked = lock.withLock { wanted }
        #expect(asked.first == 6_000_000 && asked.allSatisfy { (6_000_000..<6_064_000).contains($0) }, "\(asked)")
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
    }

    @Test func aHungConnectionIsNoticedAndReplaced() async throws {
        let file = testBytes(24_000_000)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(5) { run.downloader.snapshot().local > 2_000_000 })
        let injected = try await link.inject("hang?secs=20")
        let hang = try #require(await run.note("HANG #1", within: 10))
        #expect(hang.at.timeIntervalSince(injected) <= Self.noticedWithin)
        #expect(hang.at.timeIntervalSince(injected) >= 5)
        let back = try #require(await run.note("→ reconnected", within: 5))
        #expect(back.at.timeIntervalSince(hang.at) < 2)
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
        #expect(run.downloader.snapshot().hangs == 1)
    }

    @Test func aTrickleIsNamedAndTheConnectionKept() async throws {
        let file = testBytes(16_000_000)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(5) { run.downloader.snapshot().local > 2_000_000 })
        let injected = try await link.inject("trickle?bps=300&secs=14")
        let hang = try #require(await run.note("HANG #1", within: 10))
        #expect(hang.at.timeIntervalSince(injected) <= Self.noticedWithin)
        let named = try #require(await run.note("→ waiting on a trickle", within: 8))
        #expect(named.text.contains("the server answers"))
        #expect(run.downloader.waitingOn.hasPrefix("a trickle"))
        #expect(await run.note("is delivering again → reconnected", within: 10) != nil)
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
    }

    @Test func aDeadLinkIsNamedAndTheDownloadComesBack() async throws {
        let file = testBytes(16_000_000)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(5) { run.downloader.snapshot().local > 2_000_000 })
        let injected = try await link.inject("outage?secs=13")
        let hang = try #require(await run.note("HANG #1", within: 10))
        #expect(hang.at.timeIntervalSince(injected) <= Self.noticedWithin)
        #expect(await run.note("→ waiting on the link; back-off 1 s", within: 8) != nil)
        let back = try #require(await run.note("→ reconnected", within: 12))
        // The path is back 13 s after the injection; the back-off was at 1 s.
        #expect(back.at.timeIntervalSince(injected) < 13 + 3)
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
    }

    @Test func aServerWaitingOnItsSourcesIsNamedAndNotChurned() async throws {
        let file = testBytes(12_000_000)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file])
        defer { link.stop() }
        try await link.inject("sources?from=3000000&secs=15")
        let run = try DownloadRun(link.url("file.bin"))
        let named = try #require(await run.note("→ waiting on the sources", within: 16))
        #expect(named.text.contains("silent (0 bytes"))
        #expect(run.downloader.waitingOn == "the sources")
        let kept = run.downloader.snapshot().connections
        #expect(await run.note("is delivering again → reconnected", within: 12) != nil)
        // Kept, not replaced: no connection was opened while it waited.
        #expect(run.downloader.snapshot().connections == kept)
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
    }

    @Test func anAnswerThatBecameAnotherFileIsRefused() async throws {
        let file = testBytes(24_000_000)
        let other = testBytes(30_000_000, seed: 2)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file, "other.bin": other])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(5) { run.downloader.snapshot().local > 2_000_000 })
        // The hang makes the downloader reconnect, into the swap.
        try await link.inject("swap?to=other.bin&secs=8")
        try await link.inject("hang?secs=14")
        let refused = try #require(await run.note("the answer changed to a file of 30000000 bytes", within: 10))
        #expect(refused.text.contains("the download is of 24000000"))
        #expect(await run.note("→ waiting on the server (it answers, but not with this file)", within: 2) != nil)
        #expect(await run.note("→ reconnected", within: 12) != nil)
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
    }

    /// A server that says when to ask again is asked then, and not
    /// before: at the start, where there is nothing local to test with,
    @Test(arguments: [503, 429]) func aServerThatSaysWhenToAskAgainIsAskedThen(status: Int) async throws {
        let file = testBytes(1_000_000)
        let link = try await Badlink(mbps: 400, files: ["file.bin": file])
        defer { link.stop() }
        try await link.inject("answer?status=\(status)&count=2&after=2")
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(12) { run.complete })
        #expect(try run.localFile() == file)
        let opened = run.notes.filter { $0.text.hasPrefix("dl: open") }.map(\.at)
        try #require(opened.count == 3)
        for (one, next) in zip(opened, opened.dropFirst()) {
            #expect((2..<3).contains(next.timeIntervalSince(one)))
        }
        #expect(run.notes.contains { $0.text.contains("→ waiting on the server (it said when to ask again); back-off 2 s") })
    }

    /// and in the middle, where a reader that moves meanwhile does not
    /// have it asked sooner.
    @Test func aWaitTheServerAskedForIsKeptInTheMiddleToo() async throws {
        let file = testBytes(24_000_000)
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": file])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(5) { run.downloader.snapshot().local > 2_000_000 })
        try await link.inject("answer?status=503&count=1&after=3")
        // A jump: the next request is the one that is told to wait.
        let jump = await run.timedRead(at: 14_400_000, count: 64_000)
        #expect(jump.bytes == file[14_400_000..<14_464_000])
        #expect((3..<5).contains(jump.seconds))
        #expect(!run.notes.contains { $0.text.contains("replacement: connection lost") })
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
    }

    @Test func whatTheServerSendsInPlaceOfTheFileAsTheFirstAnswerEndsTheDownloadInWords() async throws {
        let link = try await Badlink(mbps: Self.mbps, files: ["file.bin": testBytes(1_000_000),
                                                             "instead/busy.mp4": testBytes(20_000, seed: 3)])
        defer { link.stop() }
        try await link.inject("swap?to=instead/busy.mp4&secs=30&redirect=1")
        // The downloader knows no such answer by itself: it is told how one is known.
        var tuning = Downloader.Tuning()
        tuning.refusal = { answered, _ in
            answered?.path.hasPrefix("/instead/") == true ? (instead: "the server is busy", changed: "the answer changed: the server is busy") : nil
        }
        let run = try DownloadRun(link.url("file.bin"), tuning: tuning)
        #expect(await run.until(5) { run.failed != nil })
        #expect(run.failed == "the server is busy")
        #expect(run.store.reading().local == 0)
    }
}
