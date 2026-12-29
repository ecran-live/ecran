import Domain
import Foundation
import Storage
import Testing

@Suite struct KeptLogTests {
    private func directory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("kept-log-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("logs", isDirectory: true)
    }

    private func lines(_ directory: URL, _ name: String = KeptLog.fileName) -> [String] {
        let text = (try? String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)) ?? ""
        return text.split(separator: "\n").map(String.init)
    }

    @Test func everyLineIsKeptWithItsTimeInTheOrderItWasNoted() {
        let directory = directory()
        defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
        let log = KeptLog(directory: directory) { Date(timeIntervalSince1970: 1_797_000_000.25) }
        log.note("play: first frame after 0.4 s")
        log.note("play: seek +10 s from 0:16")
        log.wait()
        #expect(lines(directory) == [
            "2026-12-11T14:40:00.250Z ==== the app started ====",
            "2026-12-11T14:40:00.250Z play: first frame after 0.4 s",
            "2026-12-11T14:40:00.250Z play: seek +10 s from 0:16",
        ])
    }

    @Test func theNextStartOfTheAppGoesOnInTheSameFile() {
        let directory = directory()
        defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
        let first = KeptLog(directory: directory)
        first.note("one")
        first.wait()
        let second = KeptLog(directory: directory)
        second.note("two")
        second.wait()
        let kept = lines(directory).map { String($0.split(separator: " ", maxSplits: 1)[1]) }
        #expect(kept == ["==== the app started ====", "one", "==== the app started ====", "two"])
    }

    @Test func aFullFileBecomesTheOldOneAndThereAreNeverMoreThanTwo() {
        let directory = directory()
        defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
        let log = KeptLog(directory: directory, limit: 400)
        for number in 1...40 { log.note("line \(number) of a play that goes on and on") }
        log.wait()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path))?.sorted() ?? []
        #expect(names == [KeptLog.fileName, KeptLog.oldFileName])
        let old = lines(directory, KeptLog.oldFileName)
        let new = lines(directory)
        // The newest lines are there, in order, the last one last; the oldest are gone.
        #expect((old + new).last?.hasSuffix("line 40 of a play that goes on and on") == true)
        #expect(!(old + new).contains { $0.hasSuffix("line 1 of a play that goes on and on") })
        #expect(old.count + new.count < 40)
        let size = (try? FileManager.default.attributesOfItem(atPath: directory.appendingPathComponent(KeptLog.fileName).path)[.size] as? Int) ?? 0
        #expect(size <= 400 + 80)
    }

    @Test func aFileTakenAwayUnderTheAppBeginsAgain() {
        let directory = directory()
        defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
        let log = KeptLog(directory: directory)
        log.note("before")
        log.wait()
        try? FileManager.default.removeItem(at: directory)
        log.note("after")
        log.wait()
        #expect(lines(directory).map { String($0.split(separator: " ", maxSplits: 1)[1]) } == ["after"])
    }

    @Test func severalLogsAreOne() {
        final class Lines: EventLog, @unchecked Sendable {
            var kept: [String] = []
            func note(_ text: String) { kept.append(text) }
        }
        let (one, two) = (Lines(), Lines())
        EventLogs([one, two]).note("search: tt0108778 put on My List")
        #expect(one.kept == ["search: tt0108778 put on My List"] && two.kept == one.kept)
    }
}
