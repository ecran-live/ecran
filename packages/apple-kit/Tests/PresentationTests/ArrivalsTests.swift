import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct ArrivalsTests {
    private let ultraman = Title(id: "tt0204714", kind: .film, name: "Ultraman")
    private let miraculous = Title(id: "tt2580046", kind: .series, name: "Miraculous")

    /// A clock a test moves.
    private final class Clock: @unchecked Sendable {
        var now = Date(timeIntervalSince1970: 1_797_033_600)
    }

    @Test func withNothingWaitedForNobodyIsAsked() async {
        let releases = FakeReleases()
        await Arrivals(waitList: MemoryWaitList(), releases: releases, log: RecordingLog()).look()
        #expect(releases.asked.isEmpty)
    }

    @Test func aTitleTheServerSaysIsHereMovesToTheArrivedAndIsNoLongerMissing() async {
        let list = MemoryWaitList(waiting: [miraculous, ultraman])
        let missing = MissingTitles()
        missing.note(ChartTitles(series: [miraculous], films: [ultraman], notHere: ["tt0204714", "tt2580046"]))
        let releases = FakeReleases { _ in ["tt0204714": false, "tt2580046": true] }
        let log = RecordingLog()
        let renewed = Counter()
        let charts = RenewedCharts(renewed)
        await Arrivals(waitList: list, releases: releases, charts: charts, missing: missing, log: log).look()
        // The lists kept on the device still mark it: they are asked for anew.
        #expect(renewed.value == 1)
        #expect(releases.asked == [["tt2580046", "tt0204714"]])
        #expect(list.arrived() == [miraculous] && list.waiting() == [ultraman])
        #expect(!missing.contains("tt2580046") && missing.contains("tt0204714"))
        #expect(log.lines == ["waiting: here now: tt2580046 (1 still waited for)"])
    }

    /// Counts the times its kept lists were said to be old.
    private struct RenewedCharts: ChartSource {
        let renewed: Counter
        init(_ renewed: Counter) { self.renewed = renewed }
        func titles(of chart: Chart) async throws -> ChartTitles { ChartTitles(series: [], films: []) }
        func renew() { renewed.bump() }
    }

    @Test func withNothingComeTheKeptListsStay() async {
        let renewed = Counter()
        let list = MemoryWaitList(waiting: [ultraman])
        await Arrivals(waitList: list, releases: FakeReleases { _ in ["tt0204714": false] }, charts: RenewedCharts(renewed), log: RecordingLog()).look()
        #expect(renewed.value == 0 && list.waiting() == [ultraman])
    }

    @Test func theServerIsAskedAgainOnlyAfterTenMinutesOrForAnotherTitle() async {
        let list = MemoryWaitList(waiting: [ultraman])
        let releases = FakeReleases()
        let clock = Clock()
        let arrivals = Arrivals(waitList: list, releases: releases, log: RecordingLog()) { clock.now }
        await arrivals.look()
        clock.now += 599
        await arrivals.look()
        #expect(releases.asked.count == 1)
        // One more is waited for: the server is told at once.
        list.wait(for: miraculous)
        await arrivals.look()
        #expect(releases.asked.count == 2 && releases.asked[1] == ["tt2580046", "tt0204714"])
        clock.now += 600
        await arrivals.look()
        #expect(releases.asked.count == 3)
    }

    @Test func aServerThatCannotBeAskedChangesNothingAndIsAskedAtTheNextLook() async {
        let list = MemoryWaitList(waiting: [ultraman])
        let fails = Counter()
        let releases = FakeReleases { _ in
            if fails.bump() == 1 { throw Failure("The server answered HTTP 404.", .status(404), from: .server) }
            return ["tt0204714": true]
        }
        let log = RecordingLog()
        let arrivals = Arrivals(waitList: list, releases: releases, log: log)
        await arrivals.look()
        #expect(list.waiting() == [ultraman] && list.arrived().isEmpty)
        #expect(log.lines == ["waiting: the server could not be asked about 1 title(s) waited for"])
        await arrivals.look()
        #expect(list.arrived() == [ultraman])
    }
}

@MainActor
@Suite struct MissingTitlesTests {
    @Test func aListSaysWhichOfItsTitlesHaveNothingToPlayAndWhichHaveAgain() {
        let one = Title(id: "tt1", kind: .series, name: "One")
        let two = Title(id: "tt2", kind: .film, name: "Two")
        let missing = MissingTitles()
        #expect(!missing.contains("tt1"))
        missing.note(ChartTitles(series: [one], films: [two], notHere: ["tt1"]))
        #expect(missing.contains("tt1") && !missing.contains("tt2"))
        // Another list knows nothing of it: it stays as it was said.
        missing.note(ChartTitles(series: [], films: [two], notHere: ["tt2"]))
        #expect(missing.contains("tt1") && missing.contains("tt2"))
        // A later list of the first no longer marks it.
        missing.note(ChartTitles(series: [one], films: []))
        #expect(!missing.contains("tt1"))
        missing.came(["tt2"])
        #expect(!missing.contains("tt2") && missing.hasCome("tt2") && !missing.hasCome("tt1"))
        // A list kept from before it came still marks it, and is not believed.
        missing.note(ChartTitles(series: [], films: [two], notHere: ["tt2"]))
        #expect(!missing.contains("tt2"))
    }
}
