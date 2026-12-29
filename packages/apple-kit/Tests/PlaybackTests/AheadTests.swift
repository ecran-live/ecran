import Foundation
@testable import Playback
import Testing

/// "Ahead": seconds of video local past the playback position.
@Suite struct AheadTests {
    @Test func aWholeFileIsAheadToItsEnd() {
        let ahead = Ahead.seconds(position: 100, duration: 1000, demuxEnd: 105, size: 1_000_000,
                                  readerPos: 110_000, complete: true) { $0 }
        #expect(ahead == 900)
    }

    @Test func whatTheDemuxerHoldsIsExactAndTheRestIsTheLocalBytesAtTheRestsBitrate() {
        // The demuxer has read to 105 s, which is byte 110,000; 445,000
        // more bytes are local, of the 890,000 that hold the last 895 s.
        let ahead = Ahead.seconds(position: 100, duration: 1000, demuxEnd: 105, size: 1_000_000,
                                  readerPos: 110_000, complete: false) { _ in 555_000 }
        #expect(ahead == 5 + 447.5)
    }

    @Test func whileTheDemuxerReadsElsewhereTheWholeFilesAverageIsUsed() {
        // Reading the index at the tail: byte 990,000 is not where 5 s is.
        let ahead = Ahead.seconds(position: 0, duration: 1000, demuxEnd: 5, size: 1_000_000,
                                  readerPos: 990_000, complete: false) { $0 == 0 ? 200_000 : $0 }
        #expect(ahead == 200)
    }

    @Test func withoutADurationThereIsNoAnswer() {
        #expect(Ahead.seconds(position: 0, duration: 0, demuxEnd: nil, size: 1_000_000,
                              readerPos: 0, complete: false) { $0 } == nil)
    }

    /// A film as an Apple TV had it: 17.26 GB of 2 h 21 min, on a link
    /// giving 150 Mbit/s.
    @Test func theFilmArrivesAsManyTimesFasterAsTheLinkIsOverItsBitrate() throws {
        let arriving = try #require(Ahead.arriving(bytesPerSecond: 18_750_000, size: 17_255_239_608, duration: 8478))
        #expect(abs(arriving - 9.2) < 0.05)
        #expect(Ahead.arriving(bytesPerSecond: 0, size: 17_255_239_608, duration: 8478) == 0)
    }

    @Test func withoutASizeOrADurationNobodyKnowsHowFastItArrives() {
        #expect(Ahead.arriving(bytesPerSecond: 18_750_000, size: nil, duration: 8478) == nil)
        #expect(Ahead.arriving(bytesPerSecond: 18_750_000, size: 17_255_239_608, duration: 0) == nil)
    }
}
