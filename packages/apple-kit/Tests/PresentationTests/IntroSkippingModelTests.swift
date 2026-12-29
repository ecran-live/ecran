import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct IntroSkippingModelTests {
    @Test func anIntroWaitsForAPressUntilSomebodyTurnsTheSwitchOn() {
        let store = MemoryIntroSkipping()
        let log = RecordingLog()
        let model = IntroSkippingModel(store: store, log: log)
        #expect(!model.skipsByItself)
        #expect(model.heading == "Intros")
        #expect(model.summary == "A press of Skip intro goes past one. Nothing is skipped by itself.")
        #expect(model.action == "Skip intros by themselves")
        model.toggle()
        #expect(model.skipsByItself && store.skipsByItself())
        #expect(model.summary.hasPrefix("Skipped by themselves"))
        #expect(model.action == "Stop skipping intros by themselves")
        #expect(log.lines == ["settings: intros are skipped by themselves"])
        model.toggle()
        #expect(!store.skipsByItself())
        #expect(log.lines.last == "settings: intros wait for a press of Skip intro")
    }

    @Test func itIsOneProfilesAndSaysWhoseInTheLanguageThePageSpeaks() {
        let store = MemoryIntroSkipping(true)
        let log = RecordingLog()
        let model = IntroSkippingModel(store: store, log: log, viewer: "Ana", phrases: .romanian)
        #expect(model.skipsByItself)
        #expect(model.heading == "Intro, pentru Ana")
        #expect(model.action == "Nu mai sări automat peste intro")
        model.toggle()
        #expect(model.action == "Sari automat peste intro")
        // The log is English whatever the page speaks.
        #expect(log.lines == ["settings: intros wait for a press of Skip intro, for Ana"])
    }
}
