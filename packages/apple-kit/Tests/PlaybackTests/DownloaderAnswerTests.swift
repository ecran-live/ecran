import Foundation
@testable import Playback
import Testing

/// How the downloader reads the server's answers.
@Suite struct DownloaderAnswerTests {
    @Test func aContentRangeIsRead() {
        let range = Downloader.contentRange("bytes 100-199/1000")
        #expect(range?.start == 100 && range?.end == 199 && range?.total == 1000)
        #expect(Downloader.contentRange("bytes 100-199/*")?.total == nil)
        #expect(Downloader.contentRange("bytes 199-100/1000") == nil)
        #expect(Downloader.contentRange(nil) == nil)
    }

    @Test func a416StillNamesTheFilesSize() {
        #expect(Downloader.unsatisfiedTotal("bytes */1000") == 1000)
        #expect(Downloader.unsatisfiedTotal("bytes 0-9/1000") == nil)
    }

    /// The two ways HTTP writes it, and what is none.
    @Test func whenToAskAgainIsReadInBothItsForms() {
        let now = Date(timeIntervalSince1970: 1_445_412_480) // Wed, 21 Oct 2015 07:28:00 GMT
        let read = { Downloader.retryAfter($0, now: now, atMost: 30) }
        #expect(read("5") == 5 && read(" 5 ") == 5)
        #expect(read("Wed, 21 Oct 2015 07:28:12 GMT") == 12)
        #expect(read("3600") == 30 && read("Wed, 21 Oct 2015 09:28:00 GMT") == 30)
        #expect(read(String(repeating: "9", count: 400)) == 30)
        #expect(read("0") == nil && read("Wed, 21 Oct 2015 07:27:00 GMT") == nil)
        for nothing in [nil, "", "soon", "-5", "5.5", "1e3"] { #expect(read(nothing) == nil) }
    }
}
