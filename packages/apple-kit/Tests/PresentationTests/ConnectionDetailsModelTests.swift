import Domain
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct ConnectionDetailsModelTests {
    @Test func theyAreShownUntilSomebodyTurnsThemOffAndThatIsKept() {
        let store = MemoryConnectionDetails()
        let log = RecordingLog()
        let model = ConnectionDetailsModel(store: store, log: log)
        #expect(model.shows && model.action == "Hide connection details")
        #expect(model.summary.hasPrefix("Shown while something loads"))
        model.toggle()
        #expect(!model.shows && !store.shows())
        #expect(model.action == "Show connection details")
        #expect(model.summary == "Hidden. The screen still says what it waits on, in words.")
        // The next launch reads what was kept.
        #expect(!ConnectionDetailsModel(store: store, log: log).shows)
        model.toggle()
        #expect(model.shows && store.shows())
        #expect(log.lines == ["settings: connection details hidden", "settings: connection details shown"])
    }
}
