import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

@Suite struct TrailerQualityTests {
    @Test func aPictureGoesByTheNameOfItsSize() {
        #expect(TrailerQuality.name(width: 1920, height: 1080) == "1080p")
        #expect(TrailerQuality.name(width: 1280, height: 720) == "720p")
        #expect(TrailerQuality.name(width: 854, height: 480) == "480p")
        #expect(TrailerQuality.name(width: 3840, height: 2160) == "2160p")
    }

    @Test func aWideFilmsPictureIsNamedByItsWidthNotItsFewerLines() {
        // As YouTube has a wide film's trailer: 1920 by 800, and 1280 by 534.
        #expect(TrailerQuality.name(width: 1920, height: 800) == "1080p")
        #expect(TrailerQuality.name(width: 1280, height: 534) == "720p")
        // An old, narrow one by its lines.
        #expect(TrailerQuality.name(width: 1440, height: 1080) == "1080p")
        #expect(TrailerQuality.name(width: 960, height: 720) == "720p")
    }

    @Test func aSizeBetweenTwoNamesGoesByTheLowerAndNoSizeByNone() {
        #expect(TrailerQuality.name(width: 1024, height: 576) == "480p")
        #expect(TrailerQuality.name(width: 1920, height: 1072) == "1080p")
        #expect(TrailerQuality.name(width: 160, height: 90) == "90p")
        #expect(TrailerQuality.name(width: 0, height: 0) == nil)
    }
}

@MainActor
@Suite struct TrailerPageModelTests {
    private let log = RecordingLog()

    private func model() -> TrailerPageModel {
        TrailerPageModel(trailer: Trailer(titleID: "tt36475261", file: URL(string: "https://server.test/secret-token/trailer/_A8hp6afV-0.mp4")!),
                         name: "Pride and Prejudice", log: log)
    }

    private func subtitle(_ id: Int, _ language: String?, forced: Bool = false) -> MediaTrack {
        MediaTrack(kind: .subtitles, id: id, language: language, isForced: forced)
    }

    @Test func itSaysItsQualityOnceTheFileIsOpenedAndEnglishSubtitlesComeOn() {
        let model = model()
        #expect(model.byline == "Trailer")
        #expect(model.quality == nil)

        // As the system's player lists a file with both: each a second time, "forced".
        let on = model.opened(width: 1920, height: 1080,
                              subtitles: [subtitle(0, "ron"), subtitle(1, "ron", forced: true), subtitle(2, "eng"), subtitle(3, "eng", forced: true)])
        #expect(on?.id == 2)
        #expect(model.quality == "1080p")
        #expect(model.byline == "Trailer · 1080p")
        #expect(model.subtitles == "English")
        #expect(log.lines.last == "title tt36475261: trailer 1080p (1920 by 1080), English subtitles on, what this profile reads")
        // The file's address may hold what opens the server: never in the log.
        #expect(!log.lines.contains { $0.contains("secret-token") })
    }

    @Test func theSubtitlesThatComeOnAreInTheLanguageTheProfileReads() {
        let trailer = Trailer(titleID: "tt36475261", file: URL(string: "https://server.test/secret-token/trailer/_A8hp6afV-0.mp4")!)
        let both = [subtitle(0, "ron"), subtitle(1, "eng")]
        let romanian = TrailerPageModel(trailer: trailer, name: "Pride and Prejudice", reads: .language("ro"), log: log)
        #expect(romanian.opened(width: 1920, height: 1080, subtitles: both)?.id == 0)
        #expect(romanian.subtitles == "Romanian")
        #expect(log.lines.last == "title tt36475261: trailer 1080p (1920 by 1080), Romanian subtitles on, what this profile reads")
        #expect(romanian.opened(width: 1920, height: 1080, subtitles: [subtitle(1, "eng")]) == nil)
        #expect(log.lines.last == "title tt36475261: trailer 1080p (1920 by 1080), no Romanian subtitles in its file (English), none on")
        let none = TrailerPageModel(trailer: trailer, name: "Pride and Prejudice", reads: .off, log: log)
        #expect(none.opened(width: 1920, height: 1080, subtitles: both) == nil)
        #expect(none.subtitles == nil)
        #expect(log.lines.last == "title tt36475261: trailer 1080p (1920 by 1080), none on: this profile reads none")
    }

    @Test func aFileWithoutSubtitlesPlaysAsItIs() {
        let model = model()
        #expect(model.opened(width: 1280, height: 534, subtitles: []) == nil)
        #expect(model.byline == "Trailer · 720p")
        #expect(model.subtitles == nil)
        #expect(log.lines.last == "title tt36475261: trailer 720p (1280 by 534), no subtitles in its file")
    }

    @Test func subtitlesOfAnotherLanguageOrOfOnlyTheForeignPartsStayOff() {
        let model = model()
        #expect(model.opened(width: 1920, height: 1080, subtitles: [subtitle(0, "ron"), subtitle(1, "eng", forced: true)]) == nil)
        #expect(model.subtitles == nil)
        #expect(log.lines.last == "title tt36475261: trailer 1080p (1920 by 1080), no English subtitles in its file (Romanian), none on")
        #expect(model.opened(width: 1920, height: 1080, subtitles: [subtitle(0, "eng", forced: true)]) == nil)
        #expect(log.lines.last == "title tt36475261: trailer 1080p (1920 by 1080), no subtitles in its file")
    }

    @Test func itsEndAndItsFailureAreSaid() {
        let model = model()
        model.played()
        model.failed()
        #expect(log.lines.suffix(2) == ["title tt36475261: trailer played to its end", "title tt36475261: trailer did not play"])
    }
}
