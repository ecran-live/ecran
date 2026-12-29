import Domain
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct TVMatchingModelTests {
    @Test func theTVIsNotMatchedUntilSomebodyTurnsItOnAndThatIsKept() {
        let store = MemoryTVMatching()
        let log = RecordingLog()
        let model = TVMatchingModel(store: store, log: log)
        #expect(!model.matches && model.action == "Match the TV to each film")
        #expect(model.summary.hasPrefix("Not matched"))
        model.toggle()
        #expect(model.matches && store.matches())
        #expect(model.action == "Do not match the TV")
        #expect(model.summary.hasPrefix("Matched to each film"))
        // The next launch reads what was kept.
        #expect(TVMatchingModel(store: store, log: log).matches)
        model.toggle()
        #expect(!model.matches && !store.matches())
        #expect(log.lines == ["settings: the TV is matched to what plays", "settings: the TV is not matched to what plays"])
    }

    @Test func itSaysItInRomanianToo() {
        let model = TVMatchingModel(store: MemoryTVMatching(true), log: RecordingLog(), phrases: { .romanian })
        #expect(model.action == "Nu mai potrivi televizorul")
        #expect(model.summary.hasPrefix("Potrivit cu fiecare film"))
    }
}
