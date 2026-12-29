import Domain
@testable import Presentation
import Testing

@Suite struct VideoWordsTests {
    @Test func aPictureIsSaidByItsSizeItsRateAndItsRange() {
        #expect(VideoWords.of(VideoFormat(framesPerSecond: 24000.0 / 1001, range: .standard, width: 1920, height: 804))
            == "1920 × 804, 23.976 a second, standard range")
        #expect(VideoWords.of(VideoFormat(framesPerSecond: 25, range: .standard, width: 1920, height: 1080))
            == "1920 × 1080, 25 a second, standard range")
        #expect(VideoWords.of(VideoFormat(framesPerSecond: 60000.0 / 1001, range: .dolbyVision, width: 3840, height: 2160))
            == "3840 × 2160, 59.94 a second, Dolby Vision")
    }

    @Test func aFileThatSaysNoRateIsSaidSo() {
        #expect(VideoWords.of(VideoFormat(framesPerSecond: nil, range: .hdr10)) == "no rate in the file's header, HDR10")
    }

    @Test func aRateIsWrittenAsItIsSpokenOf() {
        let rates: [(Double, String)] = [(24, "24"), (23.976023976, "23.976"), (29.97002997, "29.97"), (50, "50"), (59.94005994, "59.94")]
        for (rate, words) in rates { #expect(VideoWords.rate(rate) == words) }
    }
}
