import Domain
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct MobileDataModelTests {
    private let film = PlayIntent(title: Title(id: "tt0017136", kind: .film, name: "Metropolis"))
    private let other = PlayIntent(title: Title(id: "tt0015324", kind: .film, name: "Sherlock Jr."))

    @Test func onWiFiAPlayBeginsAtOnceAndNothingIsAsked() {
        let model = MobileDataModel(store: MemoryMobileData(), path: FakeNetworkPath(expensive: false), log: RecordingLog())
        #expect(model.begin(film) == film)
        #expect(model.asked == nil && !model.plays)
    }

    @Test func overMobileDataThePlayWaitsForItsAnswer() {
        let log = RecordingLog()
        let model = MobileDataModel(store: MemoryMobileData(), path: FakeNetworkPath(expensive: true), log: log)
        #expect(model.begin(film) == nil)
        #expect(model.asked == film)
        #expect(log.lines == ["play: not on Wi-Fi: asked before anything is played over mobile data"])
    }

    @Test func playIsKeptAndNothingIsAskedAgain() {
        let store = MemoryMobileData()
        let path = FakeNetworkPath(expensive: true)
        let model = MobileDataModel(store: store, path: path, log: RecordingLog())
        #expect(model.begin(film) == nil)
        #expect(model.play() == film)
        #expect(model.asked == nil && model.plays && store.plays())
        // The next play, and the next launch's: at once.
        #expect(model.begin(other) == other)
        #expect(MobileDataModel(store: store, path: path, log: RecordingLog()).begin(other) == other)
    }

    @Test func notNowKeepsNothingAndTheNextPlayAsksAgain() {
        let store = MemoryMobileData()
        let model = MobileDataModel(store: store, path: FakeNetworkPath(expensive: true), log: RecordingLog())
        #expect(model.begin(film) == nil)
        model.notNow()
        #expect(model.asked == nil && !model.plays && !store.plays())
        #expect(model.begin(other) == nil)
        #expect(model.asked == other)
    }

    /// The way to the network is asked when a play begins, each time:
    /// a phone that came home is not asked, one that left is.
    @Test func thePathIsAskedAtEachPlay() {
        let path = FakeNetworkPath(expensive: false)
        let model = MobileDataModel(store: MemoryMobileData(), path: path, log: RecordingLog())
        #expect(model.begin(film) == film)
        path.become(expensive: true)
        #expect(model.begin(film) == nil)
        model.notNow()
        path.become(expensive: false)
        #expect(model.begin(film) == film)
    }

    @Test func theSwitchPlaysWithoutAQuestionAndCanBeTurnedOffAgain() {
        let store = MemoryMobileData()
        let log = RecordingLog()
        let model = MobileDataModel(store: store, path: FakeNetworkPath(expensive: true), log: log)
        #expect(model.summary.hasPrefix("Asked before each film"))
        model.toggle()
        #expect(model.plays && store.plays())
        #expect(model.summary.hasPrefix("Films play over mobile data"))
        #expect(model.begin(film) == film)
        model.toggle()
        #expect(!model.plays && !store.plays())
        #expect(model.begin(film) == nil)
        #expect(log.lines.prefix(2) == ["settings: before a film is played over mobile data the app does not ask",
                                        "settings: before a film is played over mobile data the app asks"])
    }

    /// An answer with no question does nothing: no play begins, and
    /// nothing is kept.
    @Test func anAnswerWithNoQuestionKeepsNothing() {
        let store = MemoryMobileData()
        let model = MobileDataModel(store: store, path: FakeNetworkPath(expensive: true), log: RecordingLog())
        #expect(model.play() == nil)
        model.notNow()
        #expect(!model.plays && !store.plays())
    }

    @Test func itSaysItInRomanianToo() {
        let model = MobileDataModel(store: MemoryMobileData(true), path: FakeNetworkPath(expensive: true), log: RecordingLog(),
                                    phrases: { .romanian })
        #expect(model.summary.hasPrefix("Filmele se redau prin date mobile"))
    }
}
