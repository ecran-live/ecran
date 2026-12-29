import Domain
@testable import Presentation
import Testing

@Suite struct TrackMatchTests {
    private func subtitle(_ id: Int, _ language: String?, name: String? = nil, forced: Bool = false, sdh: Bool = false) -> MediaTrack {
        MediaTrack(kind: .subtitles, id: id, language: language, name: name, codec: "subrip", isForced: forced, isForHardOfHearing: sdh)
    }

    @Test func theSameLanguageIsFoundUnderAnyOfItsSpellings() {
        let wish = TrackWish(language: "ro")
        for spelling in ["rum", "ron", "ro", "RO", "ro-RO"] {
            #expect(TrackMatch.track(for: wish, among: [subtitle(1, "eng"), subtitle(2, spelling)])?.id == 2, "\(spelling)")
        }
    }

    @Test func aFileWithoutTheLanguageGetsNothing() {
        #expect(TrackMatch.track(for: TrackWish(language: "ro"), among: [subtitle(1, "eng"), subtitle(2, "rus"), subtitle(3, nil)]) == nil)
        #expect(TrackMatch.track(for: TrackWish(language: "ro"), among: []) == nil)
    }

    @Test func amongSeveralOfTheLanguageTheOneMostLikeTheWishIsTaken() {
        let tracks = [subtitle(1, "eng", forced: true), subtitle(2, "eng"), subtitle(3, "eng", name: "SDH", sdh: true),
                      subtitle(4, "eng", name: "Commentary")]
        #expect(TrackMatch.track(for: TrackWish(language: "en"), among: tracks)?.id == 2)
        #expect(TrackMatch.track(for: TrackWish(language: "en", isForced: true), among: tracks)?.id == 1)
        #expect(TrackMatch.track(for: TrackWish(language: "en", name: "sdh", isForHardOfHearing: true), among: tracks)?.id == 3)
        #expect(TrackMatch.track(for: TrackWish(language: "en", name: "Commentary"), among: tracks)?.id == 4)
        // Nothing tells two of them apart: the file's first.
        #expect(TrackMatch.track(for: TrackWish(language: "en"), among: [subtitle(5, "eng"), subtitle(6, "eng")])?.id == 5)
    }

    @Test func aRegionIsHeldToWhereTheFileNamesOneAndLetGoWhereItDoesNot() {
        let wish = TrackWish(language: "pt-br")
        #expect(TrackMatch.track(for: wish, among: [subtitle(1, "pt-PT"), subtitle(2, "pt-BR")])?.id == 2)
        #expect(TrackMatch.track(for: wish, among: [subtitle(1, "eng"), subtitle(2, "por")])?.id == 2)
    }

    @Test func aTrackThatNamesNoLanguageIsFoundByThat() {
        let wish = TrackWish(MediaTrack(kind: .audio, id: 1, language: "und", channels: 2))
        #expect(wish.language == nil)
        let tracks = [MediaTrack(kind: .audio, id: 1, language: "eng", channels: 6), MediaTrack(kind: .audio, id: 2, channels: 2)]
        #expect(TrackMatch.track(for: wish, among: tracks)?.id == 2)
    }

    @Test func soundIsToldApartByItsChannelsWhenNothingElseDoes() {
        let tracks = [MediaTrack(kind: .audio, id: 1, language: "eng", channels: 6), MediaTrack(kind: .audio, id: 2, language: "eng", channels: 2)]
        #expect(TrackMatch.track(for: TrackWish(language: "en", channels: 2), among: tracks)?.id == 2)
        #expect(TrackMatch.track(for: TrackWish(language: "en", channels: 8), among: tracks)?.id == 1)
    }
}
