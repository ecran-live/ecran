import Domain
import Foundation
@testable import Presentation
import Testing

@Suite struct ConnectionFactsTests {
    private let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Friends.S10.1080p.HMAX.WEB-DL",
                                url: URL(string: "https://server.test/e1.secret-token/file/a"))

    private func facts(_ sample: EngineSample?, waitingOn: String? = nil, gateOpen: Bool = false,
                       stalls: Int = 0, stallSeconds: Double = 0) -> [String] {
        ConnectionFacts.list(of: row, sample: sample, waitingOn: waitingOn, gateOpen: gateOpen,
                             stalls: stalls, stallSeconds: stallSeconds).map { "\($0.label): \($0.value)" }
    }

    @Test func beforeAnythingIsKnownItNamesTheVersionAndTheWait() {
        #expect(facts(nil) == ["Version: 1080p · Friends.S10.1080p.HMAX.WEB-DL"])
        #expect(facts(nil, waitingOn: "the link") == ["Version: 1080p · Friends.S10.1080p.HMAX.WEB-DL", "Waiting on: the link"])
    }

    @Test func whileTheStartFillsItIsTheLinkTheGateAndTheFile() {
        let sample = EngineSample(ahead: 6.2, localBytes: 47_000_000, sizeBytes: 1_815_664_880, bytesPerSecond: 2_275_000,
                                  connections: 3, hangs: 1, answeredInMs: 118.4)
        #expect(facts(sample, waitingOn: "the sources") == [
            "Version: 1080p · Friends.S10.1080p.HMAX.WEB-DL",
            "Speed: 18.2 Mb/s",
            "Server answered in: 118 ms",
            "Ahead: 6 of 20 s",
            "On this Apple TV: 47 MB of 1.8 GB",
            "Connections: 3, 1 hung",
            "Waiting on: the sources",
        ])
    }

    @Test func aServerThatHasNotAnsweredHasNoAnswerTimeAndNothingArriving() {
        let silent = "the link or the sources (nothing local yet to tell them apart)"
        #expect(facts(EngineSample(connections: 4, hangs: 1), waitingOn: silent) == [
            "Version: 1080p · Friends.S10.1080p.HMAX.WEB-DL",
            "Speed: nothing arriving",
            "Connections: 4, 1 hung",
            "Waiting on: \(silent)",
        ])
    }

    @Test func inAPlayItIsHowFarAheadAndAnyStalls() {
        let playing = EngineSample(ahead: 560, localBytes: 600_000_000, sizeBytes: 1_815_664_880, bytesPerSecond: 5_000_000,
                                   connections: 3, answeredInMs: 2_400)
        #expect(facts(playing, gateOpen: true, stalls: 1, stallSeconds: 2.3) == [
            "Version: 1080p · Friends.S10.1080p.HMAX.WEB-DL",
            "Speed: 40.0 Mb/s",
            "Server answered in: 2.4 s",
            "Ahead: 9 min",
            "On this Apple TV: 600 MB of 1.8 GB",
            "Connections: 3",
            "Stalls: 1 (2.3 s)",
        ])
        let whole = EngineSample(ahead: 900, localBytes: 1_815_664_880, sizeBytes: 1_815_664_880, complete: true, connections: 3)
        #expect(facts(whole, gateOpen: true) == [
            "Version: 1080p · Friends.S10.1080p.HMAX.WEB-DL",
            "On this Apple TV: the whole file, 1.8 GB",
            "Connections: 3",
        ])
    }

    /// A file kept a part at a time, with as much here as may be: nothing
    /// arrives, and nothing is wrong.
    @Test func aDownloadAtRestIsNotSaidToBeStuck() {
        let resting = EngineSample(ahead: 900, localBytes: 20_000_000_000, sizeBytes: 90_000_000_000, inParts: true, resting: true, connections: 4)
        #expect(facts(resting, gateOpen: true) == [
            "Version: 1080p · Friends.S10.1080p.HMAX.WEB-DL",
            "Ahead: 15 min",
            "On this Apple TV: 20.0 GB of 90.0 GB",
            "Connections: 4",
        ])
    }

    @Test func noLineHoldsAnAddress() {
        let all = facts(EngineSample(ahead: 1, localBytes: 1, sizeBytes: 2, bytesPerSecond: 1, connections: 1), waitingOn: "the link")
        #expect(all.allSatisfy { !$0.contains("secret-token") && !$0.contains("http") })
    }
}
