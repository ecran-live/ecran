import Domain
@testable import Presentation
import Testing

@Suite struct PreferredSubtitlesTests {
    private func subtitle(_ id: Int, _ language: String?, name: String? = nil, forced: Bool = false, sdh: Bool = false) -> MediaTrack {
        MediaTrack(kind: .subtitles, id: id, language: language, name: name, codec: "subrip", isForced: forced, isForHardOfHearing: sdh)
    }

    @Test func englishThenRomanianLeadTheListWhateverTheFilesOrderOrSpelling() {
        let file = [subtitle(1, "ara"), subtitle(2, "rum"), subtitle(3, "ger"), subtitle(4, "eng"), subtitle(5, "ro-RO"),
                    subtitle(6, "en", sdh: true), subtitle(7, nil, name: "English")]
        let arranged = PreferredSubtitles().arranged(file)
        #expect(arranged.first.map(\.id) == [4, 6, 2, 5])
        // A track the file does not tag is not guessed at by its name.
        #expect(arranged.rest.map(\.id) == [1, 3, 7])
        #expect(PreferredSubtitles().arranged([]).first.isEmpty)
    }

    @Test func whatStandsIsEnglishWithEveryLineThePlainTrackFirst() {
        #expect(PreferredSubtitles().standing(among: [subtitle(1, "rum"), subtitle(2, "eng", sdh: true), subtitle(3, "eng")])?.id == 3)
        // Only the one with the sounds described: that one.
        #expect(PreferredSubtitles().standing(among: [subtitle(1, "eng", sdh: true), subtitle(2, "rum")])?.id == 1)
    }

    @Test func aProfilesOwnLanguageLeadsAndIsWhatStands() {
        let romanian = PreferredSubtitles(reads: .language("ro"))
        #expect(romanian.languages == ["ro", "en"])
        let file = [subtitle(1, "eng"), subtitle(2, "ger"), subtitle(3, "rum", sdh: true), subtitle(4, "ro-RO")]
        #expect(romanian.arranged(file).first.map(\.id) == [3, 4, 1])
        #expect(romanian.arranged(file).rest.map(\.id) == [2])
        #expect(romanian.standing(among: file)?.id == 4)
        // A file without it: nothing stands, not the household's other language.
        #expect(romanian.standing(among: [subtitle(1, "eng")]) == nil)
        #expect(PreferredSubtitles().languages == ["en", "ro"])
    }

    @Test func aProfileThatReadsNoneKeepsTheHouseholdsOrderAndNothingStands() {
        let none = PreferredSubtitles(reads: .off)
        #expect(none.languages == ["en", "ro"])
        #expect(none.standing(among: [subtitle(1, "eng"), subtitle(2, "rum")]) == nil)
        #expect(none.missing(among: []) == nil)
    }

    @Test func whatAFileLacksIsTheProfilesLanguageWithEveryLine() {
        let romanian = PreferredSubtitles(reads: .language("ro"))
        #expect(romanian.missing(among: [subtitle(1, "eng"), subtitle(2, "ger")]) == "ro")
        #expect(romanian.missing(among: []) == "ro")
        // Only the foreign parts in it is not having it.
        #expect(romanian.missing(among: [subtitle(1, "rum", forced: true)]) == "ro")
        #expect(romanian.missing(among: [subtitle(1, "rum", sdh: true)]) == nil)
        #expect(PreferredSubtitles().missing(among: [subtitle(1, "rum")]) == "en")
    }

    @Test func theChoicesAreTheHouseholdsLanguagesAndNone() {
        #expect(PreferredSubtitles.choices == [.language("en"), .language("ro"), .off])
    }

    @Test func aTrackOfOnlyTheForeignPartsIsNeverTakenForItNorIsAnotherLanguage() {
        #expect(PreferredSubtitles().standing(among: [subtitle(1, "eng", forced: true), subtitle(2, "rum")]) == nil)
        #expect(PreferredSubtitles().standing(among: [subtitle(1, "rum"), subtitle(2, "ger")]) == nil)
        #expect(PreferredSubtitles().standing(among: []) == nil)
    }
}
