import Foundation
@testable import Playback
import Testing

/// What the server says in place of a file's bytes, against the imitation
/// bad link: what the downloader waits out, what ends it, and an address
/// that is over for a file that is not.
@Suite(.enabled(if: Badlink.available, "needs python3 and packages/apple-kit/Tests/Tools/badlink.py"))
struct DownloaderWordTests {
    /// A server whose words are the whole of a body, with a status of their own.
    private static let hearing: Downloader.Tuning = {
        var tuning = Downloader.Tuning()
        tuning.word = { status, body in
            guard [403, 410, 429, 503].contains(status) else { return nil }
            return Downloader.Word(rawValue: String(decoding: body, as: UTF8.self))
        }
        return tuning
    }()

    private func opened(_ run: DownloadRun) -> [Date] { run.notes.filter { $0.text.hasPrefix("dl: open") }.map(\.at) }

    @Test(arguments: [(503, Downloader.Word.notYet), (429, .busy), (503, .unavailable)])
    func aWordThatMayPassIsWaitedOutAndSaid(status: Int, word: Downloader.Word) async throws {
        let file = testBytes(1_000_000)
        let link = try await Badlink(mbps: 400, files: ["file.bin": file])
        defer { link.stop() }
        try await link.inject("answer?status=\(status)&count=1&after=2&body=\(word.rawValue)")
        let run = try DownloadRun(link.url("file.bin"), tuning: Self.hearing)
        #expect(await run.until(1.5) { run.downloader.waitingOn == "the server (\"\(word.rawValue)\")" })
        #expect(await run.until(8) { run.complete })
        #expect(try run.localFile() == file)
        #expect(run.words.map(\.word) == [word] && run.words.first?.nothingHere == true)
        let at = opened(run)
        #expect(at.count == 2 && (2..<3).contains(at[1].timeIntervalSince(at[0])))
    }

    @Test func aVersionThatIsNotForThisDeviceEndsTheDownload() async throws {
        let link = try await Badlink(mbps: 400, files: ["file.bin": testBytes(1_000_000)])
        defer { link.stop() }
        try await link.inject("answer?status=403&count=9&body=refused")
        let run = try DownloadRun(link.url("file.bin"), tuning: Self.hearing)
        #expect(await run.until(4) { run.failed != nil })
        #expect(run.failed?.hasPrefix("the server said \"refused\"") == true)
        #expect(run.words.map(\.word) == [.refused] && opened(run).count == 1)
    }

    /// In the middle: what is local stays, and the rest comes from the
    /// new address.
    @Test func aFileGoesOnFromItsNewAddressWithWhatItHas() async throws {
        let file = testBytes(24_000_000)
        let link = try await Badlink(mbps: 16, files: ["file.bin": file, "again.bin": file])
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"), tuning: Self.hearing)
        #expect(await run.until(5) { run.downloader.snapshot().local > 2_000_000 })
        try await link.inject("answer?status=410&count=9&body=ended")
        async let jump = run.timedRead(at: 14_400_000, count: 64_000)
        #expect(await run.until(4) { !run.words.isEmpty })
        let had = run.downloader.snapshot()
        #expect(run.words.map(\.word) == [.ended] && run.words.first?.nothingHere == false && run.failed == nil)
        #expect(had.phase == "readdressing" && had.local > 2_000_000)
        // Nothing is asked of the old address meanwhile, whatever the reader does.
        run.downloader.readerMoved()
        try await Task.sleep(nanoseconds: 1_500_000_000)
        #expect(opened(run).count == 2)
        // The old address has nothing to give any more.
        try FileManager.default.removeItem(at: link.directory.appendingPathComponent("file.bin"))
        try await link.inject("clear")
        run.downloader.goOn(from: link.url("again.bin"))
        #expect(await jump.bytes == file[14_400_000..<14_464_000])
        #expect(run.notes.contains { $0.text.contains("(the file's new address)") })
        #expect(await run.until(30) { run.complete })
        #expect(try run.localFile() == file)
        #expect(run.words.count == 1)
    }

    @Test func anAddressThatIsOverEndsADownloadNobodyHears() async throws {
        let link = try await Badlink(mbps: 400, files: ["file.bin": testBytes(1_000_000)])
        defer { link.stop() }
        try await link.inject("answer?status=410&count=9&body=ended")
        let alone = try DownloadRun(link.url("file.bin"), tuning: Self.hearing, hearsWords: false)
        #expect(await alone.until(4) { alone.failed == Downloader.addressIsOver })
        // And one whose owner went while a new address was asked for.
        let left = try DownloadRun(link.url("file.bin"), tuning: Self.hearing)
        #expect(await left.until(4) { left.downloader.snapshot().phase == "readdressing" })
        let state = left.downloader.handOver(onNote: nil, onSize: nil, onFailure: nil, onComplete: nil)
        #expect(state.failure == Downloader.addressIsOver)
    }

    /// A body that says nothing, one that never ends, one that is too
    /// long: the status alone is gone by, and no byte of it is the file's.
    @Test(arguments: ["body=sorry", "body=not-yet&held=1", "body=\(String(repeating: "x", count: 3000))&held=1"])
    func aBodyWithoutAWordIsItsStatus(said: String) async throws {
        let file = testBytes(1_000_000)
        let link = try await Badlink(mbps: 400, files: ["file.bin": file])
        defer { link.stop() }
        var tuning = Self.hearing
        let read = Reads()
        tuning.word = { _, body in
            read.add(body.count)
            return nil
        }
        try await link.inject("answer?status=503&count=1&after=1&\(said)")
        let run = try DownloadRun(link.url("file.bin"), tuning: tuning)
        #expect(await run.until(8) { run.complete })
        #expect(try run.localFile() == file)
        #expect(run.words.isEmpty && read.all.count == 1 && read.all.allSatisfy { $0 <= 1024 })
        #expect(run.notes.contains { $0.text.contains("HTTP 503") })
        let at = opened(run)
        #expect(at.count == 2 && (1..<4).contains(at[1].timeIntervalSince(at[0])))
    }

    private final class Reads: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [Int] = []
        var all: [Int] { lock.withLock { kept } }
        func add(_ count: Int) { lock.withLock { kept.append(count) } }
    }

    /// Without somebody who knows the server's words, its statuses mean
    /// what they mean anywhere.
    @Test func aServerWhoseWordsNobodyKnowsIsHeardByItsStatus() async throws {
        let link = try await Badlink(mbps: 400, files: ["file.bin": testBytes(1_000_000)])
        defer { link.stop() }
        try await link.inject("answer?status=410&count=9&body=ended")
        let run = try DownloadRun(link.url("file.bin"))
        #expect(await run.until(4) { run.failed != nil })
        #expect(run.failed == "the server answered HTTP 410: this file cannot be fetched" && run.words.isEmpty)
    }
}
