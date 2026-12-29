import Domain
import Testing

@Suite struct DisplayRateTests {
    @Test func aFilesRateIsTheKnownRateItMeans() {
        let film = 24000.0 / 1001
        let rates: [(Double, Double)] = [
            (film, film), (23.976, film), (23.98, film),
            // A careless muxer's header (seen in other players' logs).
            (23.8095, film),
            (24, 24), (25, 25), (30000.0 / 1001, 30000.0 / 1001), (29.97, 30000.0 / 1001), (30, 30),
            (50, 50), (59.94, 60000.0 / 1001), (60, 60),
        ]
        for (said, meant) in rates { #expect(DisplayRate.of(said) == meant, "\(said)") }
    }

    @Test func aFilmsRateIsNeverMadeTwentyFour() {
        #expect(DisplayRate.of(24000.0 / 1001) != 24)
        #expect(DisplayRate.of(24) != 24000.0 / 1001)
    }

    @Test func aRateNoSetHasAsksNothing() {
        for rate in [nil, 0, -25, 12, 15, 20, 27, 40, 90, 120, 1000, Double.nan, Double.infinity] as [Double?] {
            #expect(DisplayRate.of(rate) == nil, "\(String(describing: rate))")
        }
    }

    @Test func aFileAsksForItsRateInTheStandardRangeWhateverItsOwn() {
        let film = 24000.0 / 1001
        #expect(DisplayRequest(showing: VideoFormat(framesPerSecond: film)) == DisplayRequest(hertz: film, range: .standard))
        // The player draws every picture in the standard range today.
        #expect(DisplayRequest(showing: VideoFormat(framesPerSecond: 24, range: .dolbyVision)) == DisplayRequest(hertz: 24, range: .standard))
        #expect(DisplayRequest(showing: VideoFormat(framesPerSecond: nil)) == nil)
        #expect(DisplayRequest(showing: VideoFormat(framesPerSecond: 12.5)) == nil)
    }
}
