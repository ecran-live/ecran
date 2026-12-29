import Foundation
@testable import Playback
import Testing

/// The shelf: one file kept beyond the play that asked for it, against
/// the imitation bad link. Every test that ends with a file compares it
/// byte for byte.
@Suite(.enabled(if: Badlink.available, "needs python3 and packages/apple-kit/Tests/Tools/badlink.py"))
struct FileShelfTests {
    /// A shelf over a directory of its own, with every note kept.
    private final class Kept {
        let shelf = FileShelf()
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("shelf-\(UUID().uuidString)", isDirectory: true)
        private let lock = NSLock()
        private var kept: [String] = []

        deinit { try? FileManager.default.removeItem(at: directory) }

        var notes: [String] { lock.withLock { kept } }

        func fetch(_ key: String, _ url: URL, budget: DiskBudget? = nil) {
            shelf.fetch(key: key, url: url, userAgent: "EcranKit-tests", directory: directory, budget: { budget }) { [weak self] text in
                self?.lock.withLock { self?.kept.append(text) }
            }
        }

        var files: Int {
            ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).count
        }

        func until(_ seconds: TimeInterval, _ condition: () -> Bool) async -> Bool {
            let deadline = Date().addingTimeInterval(seconds)
            while Date() < deadline {
                if condition() { return true }
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            return condition()
        }
    }

    /// A flag a closure on any thread may raise.
    private final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var raised = false
        var isRaised: Bool { lock.withLock { raised } }
        func raise() { lock.withLock { raised = true } }
    }

    @Test func aFileFetchedOntoTheShelfIsTakenWholeByItsPlay() async throws {
        let file = testBytes(8_000_000)
        let link = try await Badlink(mbps: 400, files: ["next.bin": file])
        defer { link.stop() }
        let kept = Kept()
        kept.fetch("episode 2", link.url("next.bin"))
        #expect(await kept.until(20) { kept.shelf.progress(of: "episode 2")?.complete == true })
        // The store is whole a moment before the download says so, on
        // its own queue: the hand-over below is asked what the download
        // knows, so the test waits for its word.
        #expect(await kept.until(5) { kept.notes.contains { $0.contains("whole file local") } })
        #expect(kept.shelf.progress(of: "episode 3") == nil)
        let taken = try #require(kept.shelf.take("episode 2"))
        defer { taken.discard() }
        #expect(kept.shelf.isEmpty)
        // Its play learns from the hand-over what it missed.
        let state = taken.downloader.handOver(onNote: nil, onSize: nil, onFailure: nil, onComplete: nil)
        #expect(state.complete && state.size == 8_000_000 && state.failure == nil && state.connections == 1)
        #expect(try Data(contentsOf: taken.store.fileURL) == file)
        #expect(kept.notes.contains { $0.contains("whole file local") })
    }

    @Test func aFileTakenBeforeItIsWholeGoesOnArrivingForItsPlay() async throws {
        let file = testBytes(8_000_000)
        let link = try await Badlink(mbps: 16, files: ["next.bin": file])
        defer { link.stop() }
        let kept = Kept()
        kept.fetch("episode 2", link.url("next.bin"))
        #expect(await kept.until(10) { (kept.shelf.progress(of: "episode 2")?.local ?? 0) > 1_000_000 })
        let taken = try #require(kept.shelf.take("episode 2"))
        defer { taken.discard() }
        let whole = Flag()
        let state = taken.downloader.handOver(onNote: nil, onSize: nil, onFailure: nil, onComplete: { whole.raise() })
        #expect(!state.complete && state.size == 8_000_000)
        #expect(await kept.until(20) { whole.isRaised })
        #expect(try Data(contentsOf: taken.store.fileURL) == file)
        // The same connection: nothing was asked for twice.
        #expect(taken.downloader.snapshot().connections == 1)
    }

    // The file of a play that was left.

    /// A store and its download as a play has them, under way.
    private func playing(_ url: URL, in kept: Kept) throws -> (store: ByteStore, downloader: Downloader) {
        let store = try ByteStore(directory: kept.directory, name: "\(UUID().uuidString).part")
        let downloader = Downloader(url: url, store: store, userAgent: "EcranKit-tests")
        downloader.start()
        return (store, downloader)
    }

    @Test func aFileAPlayLeavesIsKeptAsItIsAndGoesOnArrivingForThePlayThatTakesItUpAgain() async throws {
        let file = testBytes(8_000_000)
        let link = try await Badlink(mbps: 16, files: ["film.bin": file])
        defer { link.stop() }
        let kept = Kept()
        let play = try playing(link.url("film.bin"), in: kept)
        #expect(await kept.until(10) { play.store.reading().local > 1_000_000 })
        // The play is left: its file goes on the shelf, download and all.
        #expect(kept.shelf.keep(key: "the film", store: play.store, downloader: play.downloader))
        let before = try #require(kept.shelf.progress(of: "the film"))
        #expect(before.local > 1_000_000 && !before.complete && before.size == 8_000_000)
        // Nobody plays, and it goes on arriving.
        #expect(await kept.until(10) { (kept.shelf.progress(of: "the film")?.local ?? 0) > before.local })
        let taken = try #require(kept.shelf.take("the film"))
        defer { taken.discard() }
        #expect(taken.store === play.store)
        let whole = Flag()
        let state = taken.downloader.handOver(onNote: nil, onSize: nil, onFailure: nil, onComplete: { whole.raise() })
        #expect(state.size == 8_000_000 && state.failure == nil)
        #expect(await kept.until(20) { whole.isRaised || taken.downloader.snapshot().complete })
        #expect(try Data(contentsOf: taken.store.fileURL) == file)
        // The same connection all along: nothing was asked for twice.
        #expect(taken.downloader.snapshot().connections == 1)
    }

    @Test func aWholeFileAPlayLeavesIsThereWholeForTheNextPlayOfIt() async throws {
        let file = testBytes(4_000_000)
        let link = try await Badlink(mbps: 400, files: ["film.bin": file])
        defer { link.stop() }
        let kept = Kept()
        let play = try playing(link.url("film.bin"), in: kept)
        #expect(await kept.until(20) { play.downloader.snapshot().complete })
        #expect(kept.shelf.keep(key: "the film", store: play.store, downloader: play.downloader))
        #expect(kept.shelf.progress(of: "the film")?.complete == true)
        let taken = try #require(kept.shelf.take("the film"))
        defer { taken.discard() }
        let state = taken.downloader.handOver(onNote: nil, onSize: nil, onFailure: nil, onComplete: nil)
        #expect(state.complete && state.connections == 1)
        #expect(try Data(contentsOf: taken.store.fileURL) == file)
    }

    @Test func aFileWithNothingOfItHereIsNotKept() async throws {
        let link = try await Badlink(mbps: 16, files: ["film.bin": testBytes(1_000_000)])
        defer { link.stop() }
        let kept = Kept()
        // Never started: no byte of it has come.
        let store = try ByteStore(directory: kept.directory, name: "\(UUID().uuidString).part")
        let downloader = Downloader(url: link.url("film.bin"), store: store, userAgent: "EcranKit-tests")
        #expect(kept.files == 1)
        #expect(!kept.shelf.keep(key: "the film", store: store, downloader: downloader))
        #expect(kept.shelf.isEmpty)
        #expect(await kept.until(5) { kept.files == 0 })
    }

    @Test func aFileAPlayLeavesTakesThePlaceOfTheOneKeptReadyAndAnotherPlayDropsIt() async throws {
        let link = try await Badlink(mbps: 16, files: ["next.bin": testBytes(8_000_000), "film.bin": testBytes(8_000_000)])
        defer { link.stop() }
        let kept = Kept()
        kept.fetch("episode 2", link.url("next.bin"))
        #expect(await kept.until(10) { (kept.shelf.progress(of: "episode 2")?.local ?? 0) > 200_000 })
        let play = try playing(link.url("film.bin"), in: kept)
        #expect(await kept.until(10) { play.store.reading().local > 200_000 })
        #expect(kept.files == 2)
        #expect(kept.shelf.keep(key: "episode 1", store: play.store, downloader: play.downloader))
        // One file on the shelf: the next episode's is gone.
        #expect(kept.shelf.progress(of: "episode 2") == nil)
        #expect(await kept.until(5) { kept.files == 1 })
        #expect(kept.shelf.take("another film") == nil)
        #expect(await kept.until(5) { kept.files == 0 })
    }

    @Test func aPlayOfAnythingElseDropsWhatWasKept() async throws {
        let link = try await Badlink(mbps: 16, files: ["next.bin": testBytes(8_000_000)])
        defer { link.stop() }
        let kept = Kept()
        kept.fetch("episode 2", link.url("next.bin"))
        #expect(await kept.until(10) { (kept.shelf.progress(of: "episode 2")?.local ?? 0) > 500_000 })
        #expect(kept.files == 1)
        #expect(kept.shelf.take("another film") == nil)
        #expect(kept.shelf.isEmpty)
        #expect(await kept.until(5) { kept.files == 0 })
    }

    @Test func aFileThatDoesNotFitBesideTheOneThatPlaysIsRemoved() async throws {
        let link = try await Badlink(mbps: 16, files: ["next.bin": testBytes(8_000_000)])
        defer { link.stop() }
        let kept = Kept()
        // 1 MB over the floor is free: 8 MB do not fit.
        kept.fetch("episode 2", link.url("next.bin"), budget: DiskBudget(free: DiskBudget.floorBytes + 1_000_000, total: 0))
        #expect(await kept.until(10) { kept.shelf.isEmpty })
        #expect(kept.notes.contains("does not fit beside the file that plays: 0.01 GB against a budget of 0.00 GB; removed"))
        #expect(await kept.until(5) { kept.files == 0 })
        #expect(kept.shelf.take("episode 2") == nil)
    }

    @Test func aFileThatFitsStays() async throws {
        let file = testBytes(2_000_000)
        let link = try await Badlink(mbps: 400, files: ["next.bin": file])
        defer { link.stop() }
        let kept = Kept()
        kept.fetch("episode 2", link.url("next.bin"), budget: DiskBudget(free: DiskBudget.floorBytes + 2_000_000, total: 0))
        #expect(await kept.until(10) { kept.shelf.progress(of: "episode 2")?.complete == true })
        kept.shelf.drop("episode 2")
    }

    @Test func aFileTheServerRefusesIsRemovedAndSaidSo() async throws {
        let link = try await Badlink(mbps: 16, files: ["other.bin": testBytes(1000)])
        defer { link.stop() }
        let kept = Kept()
        kept.fetch("episode 2", link.url("missing.bin"))
        #expect(await kept.until(10) { kept.shelf.isEmpty })
        #expect(kept.notes.contains { $0.hasPrefix("could not be kept ready: ") && $0.hasSuffix("; removed") })
        #expect(await kept.until(5) { kept.files == 0 })
    }

    @Test func dropRemovesOnlyTheFileItNamesAndASecondFetchTakesThePlaceOfTheFirst() async throws {
        let link = try await Badlink(mbps: 16, files: ["a.bin": testBytes(8_000_000), "b.bin": testBytes(8_000_000, seed: 2)])
        defer { link.stop() }
        let kept = Kept()
        kept.fetch("a", link.url("a.bin"))
        #expect(await kept.until(10) { kept.shelf.progress(of: "a")?.size != nil })
        #expect(!kept.shelf.drop("b"))
        #expect(kept.shelf.progress(of: "a") != nil)
        kept.fetch("b", link.url("b.bin"))
        #expect(kept.shelf.progress(of: "a") == nil)
        #expect(await kept.until(10) { kept.shelf.progress(of: "b")?.size != nil && kept.files == 1 })
        #expect(kept.shelf.drop("b"))
        #expect(kept.shelf.isEmpty)
        #expect(await kept.until(5) { kept.files == 0 })
    }
}
