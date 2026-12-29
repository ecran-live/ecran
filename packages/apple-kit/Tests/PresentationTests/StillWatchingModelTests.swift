import Domain
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct StillWatchingModelTests {
    @Test func nobodyIsAskedUntilSomebodyTurnsItOnAndThatIsKept() {
        let store = MemoryStillWatching()
        let log = RecordingLog()
        let model = StillWatchingModel(store: store, log: log)
        #expect(!model.asks && model.action == "Ask whether anybody is still watching")
        #expect(model.summary.hasPrefix("Nobody is asked"))
        model.toggle()
        #expect(model.asks && store.asks())
        #expect(model.action == "Do not ask")
        #expect(model.summary.hasPrefix("After three episodes and an hour and a half"))
        // The next launch reads what was kept.
        #expect(StillWatchingModel(store: store, log: log).asks)
        model.toggle()
        #expect(!model.asks && !store.asks())
        #expect(log.lines == ["settings: after a long sitting the app asks whether anybody is still watching",
                              "settings: after a long sitting the app does not ask whether anybody is still watching"])
    }

    @Test func itSaysItInRomanianToo() {
        let model = StillWatchingModel(store: MemoryStillWatching(true), log: RecordingLog(), phrases: { .romanian })
        #expect(model.action == "Nu mai întreba")
        #expect(model.summary.hasPrefix("După trei episoade"))
    }
}
