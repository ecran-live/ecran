import Domain
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct SubtitleStyleModelTests {
    @Test func theLookIsTheOneThePlayerKeepsAndAChangeIsKeptAtOnce() {
        let store = MemorySubtitleLook(SubtitleLook(size: .large))
        let log = RecordingLog()
        let model = SubtitleStyleModel(store: store, language: MemorySubtitleLanguage(), log: log, viewer: "Ana")
        #expect(model.look == SubtitleLook(size: .large))
        #expect(model.summary == "English · Large")
        model.setBackground(true)
        model.choose(.small)
        #expect(store.look() == SubtitleLook(size: .small, hasBackground: true))
        #expect(model.summary == "English · Small, on a dark background")
        #expect(log.lines == ["settings: subtitles drawn large, on a dark background",
                              "settings: subtitles drawn small, on a dark background"])
        // The same again writes and says nothing.
        model.choose(.small)
        #expect(log.lines.count == 2)
    }

    @Test func whatThePanelChangedIsReadAgain() {
        let store = MemorySubtitleLook()
        let model = SubtitleStyleModel(store: store, language: MemorySubtitleLanguage(), log: RecordingLog())
        #expect(model.look == .standard && model.summary == "English · Medium")
        store.keep(SubtitleLook(size: .large, hasBackground: true))
        model.refresh()
        #expect(model.look == SubtitleLook(size: .large, hasBackground: true))
    }

    @Test func theLanguageThatIsOnByItselfIsChosenFromTheHouseholdsAndKeptAtOnce() {
        let language = MemorySubtitleLanguage()
        let log = RecordingLog()
        let model = SubtitleStyleModel(store: MemorySubtitleLook(), language: language, log: log)
        #expect(model.reads == .language("en"))
        #expect(model.languages.map(model.name(of:)) == ["English", "Romanian", "Off"])
        model.read(.language("ro"))
        #expect(language.language() == .language("ro"))
        #expect(model.summary == "Romanian · Medium")
        model.read(.off)
        #expect(language.language() == .off)
        #expect(model.summary == "Off unless chosen while playing · Medium")
        #expect(log.lines == ["settings: Romanian subtitles on by themselves", "settings: no subtitles on by themselves"])
        // The same again writes and says nothing.
        model.read(.off)
        #expect(log.lines.count == 2)
    }

    @Test func thePageSpeaksRomanianWhereTheAppDoesAndTheLogStaysEnglish() {
        let log = RecordingLog()
        let model = SubtitleStyleModel(store: MemorySubtitleLook(), language: MemorySubtitleLanguage(), log: log, phrases: .romanian)
        #expect(model.languages.map(model.name(of:)) == ["Engleză", "Română", "Oprită"])
        model.read(.language("ro"))
        #expect(model.summary == "Română · Medie")
        #expect(log.lines == ["settings: Romanian subtitles on by themselves"])
    }

    @Test func aLineOfEachSizeIsAsTallAsTheRendererDrawsIt() {
        #expect(SubtitleLook.Size.allCases.map(\.lineHeight) == [36, 46, 58])
    }
}
