import Domain
@testable import Presentation
import Testing

@Suite struct TrackWordsTests {
    @Test func aLanguageIsNamedAsAPersonNamesIt() {
        #expect(TrackWords.name(of: MediaTrack(kind: .subtitles, id: 1, language: "rum")) == "Romanian")
        #expect(TrackWords.name(of: MediaTrack(kind: .subtitles, id: 1, language: "cze", name: "Czechia")) == "Czech")
        #expect(TrackWords.name(of: MediaTrack(kind: .subtitles, id: 1, language: "ro-RO")) == "Romanian")
        #expect(TrackWords.name(of: MediaTrack(kind: .subtitles, id: 1, language: "sr-Latn-RS", name: "Latin, Serbia")) == "Serbian")
    }

    @Test func theCountryIsSaidOnlyWhereItTellsTwoTracksApart() {
        let brazil = MediaTrack(kind: .subtitles, id: 1, language: "pt-BR")
        let portugal = MediaTrack(kind: .subtitles, id: 2, language: "pt-PT")
        let dub = MediaTrack(kind: .audio, id: 1, language: "pt-PT")
        #expect(TrackWords.name(of: brazil, among: [brazil, dub]) == "Portuguese")
        #expect(TrackWords.name(of: brazil, among: [brazil, portugal]) == "Portuguese (Brazil)")
        #expect(TrackWords.name(of: portugal, among: [brazil, portugal]) == "Portuguese (Portugal)")
        // Two tracks tagged alike are told apart by the small print, not by a country.
        let twin = MediaTrack(kind: .subtitles, id: 3, language: "pt-BR", name: "SDH")
        #expect(TrackWords.name(of: brazil, among: [brazil, twin]) == "Portuguese")
    }

    @Test func aTrackWithoutALanguageGoesByTheFilesNameOrItsNumber() {
        #expect(TrackWords.name(of: MediaTrack(kind: .audio, id: 2, language: "und", name: "Director's commentary")) == "Director's commentary")
        #expect(TrackWords.name(of: MediaTrack(kind: .audio, id: 2)) == "Track 2")
        #expect(TrackWords.name(of: MediaTrack(kind: .audio, id: 3, language: "qzz")) == "Track 3")
    }

    @Test func theSmallPrintHoldsTheFilesOwnWords() {
        #expect(TrackWords.detail(of: MediaTrack(kind: .audio, id: 1, language: "eng", name: "Commentary", codec: "eac3", channels: 6))
            == "5.1 · eac3 · Commentary")
        #expect(TrackWords.detail(of: MediaTrack(kind: .audio, id: 1, language: "eng", codec: "aac", channels: 2)) == "stereo · aac")
        #expect(TrackWords.detail(of: MediaTrack(kind: .subtitles, id: 1, language: "srp", name: "Latin, Serbia")) == "Latin, Serbia")
        #expect(TrackWords.detail(of: MediaTrack(kind: .subtitles, id: 1, language: "eng", isForced: true)) == "Only the foreign parts")
        #expect(TrackWords.detail(of: MediaTrack(kind: .subtitles, id: 1, language: "eng", name: "SDH", isForHardOfHearing: true))
            == "With the sounds described · SDH")
        #expect(TrackWords.detail(of: MediaTrack(kind: .subtitles, id: 1, language: "eng")) == nil)
        // A name already used as the track's name is not said twice.
        #expect(TrackWords.detail(of: MediaTrack(kind: .subtitles, id: 1, name: "Signs")) == nil)
    }

    @Test func theBarSaysWhatIsOn() {
        let audio = MediaTrack(kind: .audio, id: 1, language: "eng", isOn: true)
        #expect(TrackWords.summary(of: [audio]) == "No subtitles in this file · English audio")
        #expect(TrackWords.summary(of: [audio, MediaTrack(kind: .subtitles, id: 1, language: "rum")]) == "Subtitles off · English audio")
        #expect(TrackWords.summary(of: [audio, MediaTrack(kind: .subtitles, id: 1, language: "ro-RO", isOn: true)])
            == "Romanian subtitles · English audio")
        #expect(TrackWords.summary(of: [MediaTrack(kind: .audio, id: 1, isOn: true), MediaTrack(kind: .subtitles, id: 1, isOn: true)])
            == "Subtitles on")
    }
}
