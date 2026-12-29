import Domain
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct SearchKeyboardModelTests {
    @Test func theAppsOwnKeysUntilSomebodyChoosesTheAppleTVsAndThatIsKept() {
        let store = MemorySearchKeyboard()
        let log = RecordingLog()
        let model = SearchKeyboardModel(store: store, log: log)
        #expect(model.keyboard == .qwerty && model.action == "Use the Apple TV's keyboard")
        #expect(model.summary.hasPrefix("QWERTY"))
        model.toggle()
        #expect(model.keyboard == .system && store.keyboard() == .system)
        #expect(model.action == "Use the QWERTY keyboard")
        #expect(model.summary.hasPrefix("The Apple TV's own"))
        // The next launch reads what was kept.
        #expect(SearchKeyboardModel(store: store, log: log).keyboard == .system)
        model.toggle()
        #expect(model.keyboard == .qwerty && store.keyboard() == .qwerty)
        #expect(log.lines == ["settings: the search is typed on the Apple TV's own keyboard",
                              "settings: the search is typed on the app's QWERTY keys"])
    }
}
