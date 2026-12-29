import Foundation
@testable import Playback
import Testing
import TestSupport

/// A download of a server that is held to its key: who gets a request, and
/// what becomes of the file when another answers.
@Suite(.enabled(if: Badlink.available, "needs python3 and packages/apple-kit/Tests/Tools/badlink.py"))
struct DownloaderTrustTests {
    private func holding(_ shown: ShownCertificate) -> Downloader.Trust {
        let held = shown.held
        return { held.isShown(by: $0) }
    }

    @Test func aFileComesFromTheServerThatShowsItsKey() async throws {
        let file = testBytes(6_000_000), own = try ShownCertificate()
        let link = try await Badlink(mbps: 400, files: ["file.bin": file], shows: own)
        defer { link.stop() }
        let run = try DownloadRun(link.encrypted("file.bin"), trust: holding(own))
        #expect(await run.until(10) { run.complete })
        #expect(try run.localFile() == file)
        // Without its key to hold it to, the system takes it for nobody's.
        let unheld = try DownloadRun(link.encrypted("file.bin"))
        #expect(await unheld.until(2) { unheld.notes.contains { $0.text.contains("failed") } })
        #expect(unheld.size == nil)
    }

    @Test func anotherServerGetsNothingAndEndsADownloadWithNothingHere() async throws {
        let own = try ShownCertificate(), other = try ShownCertificate()
        let link = try await Badlink(mbps: 400, files: ["file.bin": testBytes(1_000_000)], shows: other)
        defer { link.stop() }
        let run = try DownloadRun(link.encrypted("file.bin"), trust: holding(own))
        #expect(await run.until(4) { run.failed == Downloader.anotherAnswers })
        #expect(run.size == nil && run.downloader.snapshot().local == 0)
        #expect(run.notes.filter { $0.text.hasPrefix("dl: open") }.count == 1)
    }

    /// In the middle of a film: what is here plays on, and the file goes on
    /// once its own server is back.
    @Test func anotherServerInTheMiddleIsWaitedOut() async throws {
        let file = testBytes(24_000_000), own = try ShownCertificate(), other = try ShownCertificate()
        let link = try await Badlink(mbps: 16, files: ["file.bin": file], shows: own, other: other)
        defer { link.stop() }
        let run = try DownloadRun(link.encrypted("file.bin"), trust: holding(own))
        #expect(await run.until(5) { run.downloader.snapshot().local > 1_000_000 })
        try await link.inject("another?secs=4")
        // A jump: a connection of its own, which the other one answers.
        async let jump = run.timedRead(at: 20_000_000, count: 64_000)
        #expect(await run.until(6) { run.downloader.waitingOn.contains(Downloader.anotherAnswers) })
        #expect(run.failed == nil)
        #expect(await jump.bytes == file[20_000_000..<20_064_000])
        #expect(run.failed == nil)
    }

    @Test func nothingIsAskedInTheClearOfAServerThatIsHeld() async throws {
        let own = try ShownCertificate()
        let link = try await Badlink(mbps: 400, files: ["file.bin": testBytes(1_000_000)], shows: own)
        defer { link.stop() }
        let run = try DownloadRun(link.url("file.bin"), trust: holding(own))
        #expect(await run.until(2) { run.failed != nil })
        #expect(run.notes.allSatisfy { !$0.text.hasPrefix("dl: open") })
    }

    @Test func aServerThatIsHeldLeadsNowhereElse() async throws {
        let own = try ShownCertificate()
        let link = try await Badlink(mbps: 400, files: ["file.bin": testBytes(1_000_000), "other.bin": testBytes(500_000, seed: 2)], shows: own)
        defer { link.stop() }
        try await link.inject("swap?to=other.bin&secs=20&redirect=1")
        let run = try DownloadRun(link.encrypted("file.bin"), trust: holding(own))
        #expect(await run.until(3) { run.notes.contains { $0.text.contains("HTTP 302") } })
        #expect(run.size == nil)
    }
}
