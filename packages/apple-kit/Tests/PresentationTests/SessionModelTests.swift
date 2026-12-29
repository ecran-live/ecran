import Domain
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct SessionModelTests {
    @Test func aFreshInstallHasNoLink() {
        let session = SessionModel(store: MemoryServerLinkStore(), log: RecordingLog())
        #expect(session.link == nil)
    }

    @Test func aKeptLinkIsThereAtLaunch() {
        let kept = ServerLink(host: "server.test", kept: "a made-up way back to server.test")
        let session = SessionModel(store: MemoryServerLinkStore(holding: kept), log: RecordingLog())
        #expect(session.link == kept)
    }

    @Test func connectingKeepsTheLink() {
        let store = MemoryServerLinkStore()
        let session = SessionModel(store: store, log: RecordingLog())
        session.connect(ServerLink(host: "server.test", kept: "a made-up way back to server.test"))
        #expect(session.link?.host == "server.test")
        #expect(store.load() == session.link)
    }

    @Test func aStoreThatRefusesStillConnectsForThisLaunchAndSaysSo() {
        let log = RecordingLog()
        let session = SessionModel(store: MemoryServerLinkStore(refuses: true), log: log)
        session.connect(ServerLink(host: "server.test", kept: "a made-up way back to server.test"))
        #expect(session.link != nil)
        #expect(log.lines.contains { $0.contains("could not be kept") })
    }

    @Test func forgettingRemovesItFromTheStore() {
        let store = MemoryServerLinkStore(holding: ServerLink(host: "server.test", kept: "a made-up way back to server.test"))
        let session = SessionModel(store: store, log: RecordingLog())
        session.forget()
        #expect(session.link == nil)
        #expect(store.load() == nil)
    }

    @Test func theLogNeverHoldsWhatOpensTheServer() {
        let log = RecordingLog()
        let session = SessionModel(store: MemoryServerLinkStore(), log: log)
        session.connect(ServerLink(host: "server.test", kept: "a made-up secret-token"))
        session.forget()
        #expect(!log.lines.isEmpty)
        #expect(log.lines.allSatisfy { !$0.contains("secret-token") })
    }

    // MARK: a server that took this device back

    private let joined = ServerLink(host: "server.test", kept: "a made-up secret-token")
    private let left = ServerLink(host: "server.test", kept: "what is left", isParted: true)

    @Test func aServerThatTookTheDeviceBackLeavesNoLinkAndWhatOpenedItIsForgotten() {
        let store = MemoryServerLinkStore(holding: joined)
        let session = SessionModel(store: store, log: RecordingLog())
        session.part(from: joined, left: left)
        #expect(session.link == nil && session.parted == left)
        #expect(store.load() == left)
        // And it is so at the next launch.
        let next = SessionModel(store: store, log: RecordingLog())
        #expect(next.link == nil && next.parted == left)
        next.connect(joined)
        #expect(next.link == joined && next.parted == nil)
    }

    @Test func whileSomethingPlaysThePageWaitsAndTheCredentialDoesNot() {
        let store = MemoryServerLinkStore(holding: joined)
        let session = SessionModel(store: store, log: RecordingLog())
        session.playBegan()
        session.part(from: joined, left: left)
        session.part(from: joined, left: left)
        #expect(session.link == joined && session.parted == nil)
        #expect(store.load() == left)
        session.playEnded()
        #expect(session.link == nil && session.parted == left)
    }

    @Test func itSaysWhetherSomethingPlays() {
        let session = SessionModel(store: MemoryServerLinkStore(holding: joined), log: RecordingLog())
        #expect(!session.isPlaying)
        session.playBegan()
        #expect(session.isPlaying)
        session.playEnded()
        #expect(!session.isPlaying)
    }

    @Test func aLateAnswerToALinkThatWasLeftChangesNothing() {
        let other = ServerLink(host: "other.test", kept: "another")
        let store = MemoryServerLinkStore(holding: joined)
        let session = SessionModel(store: store, log: RecordingLog())
        session.connect(other)
        session.part(from: joined, left: left)
        #expect(session.link == other && session.parted == nil && store.load() == other)
        // Nor does one held back by a play, once another server was joined.
        session.playBegan()
        session.part(from: other, left: left)
        session.connect(joined)
        session.playEnded()
        #expect(session.link == joined && session.parted == nil)
    }

    // MARK: another server at its address

    @Test func anotherServerAtTheAddressIsSaidAndNothingIsForgotten() {
        let store = MemoryServerLinkStore(holding: joined), log = RecordingLog()
        let session = SessionModel(store: store, log: log)
        session.anotherAnswers(on: joined)
        #expect(session.link == nil && session.strange == joined && session.parted == nil)
        #expect(store.load() == joined)
        #expect(log.lines.allSatisfy { !$0.contains("secret-token") })
        // It is looked for again when somebody comes back, and at the next start.
        session.lookAgain()
        #expect(session.link == joined && session.strange == nil)
        #expect(SessionModel(store: store, log: log).link == joined)
        // Paired again, it is the server there is.
        session.anotherAnswers(on: joined)
        session.connect(left)
        #expect(session.link == left && session.strange == nil)
    }

    @Test func whileSomethingPlaysAnotherServerIsSaidAfterwards() {
        let session = SessionModel(store: MemoryServerLinkStore(holding: joined), log: RecordingLog())
        session.playBegan()
        session.anotherAnswers(on: joined)
        #expect(session.link == joined && session.strange == nil)
        session.playEnded()
        #expect(session.link == nil && session.strange == joined)
        // A late answer to a link that was left says nothing of this one.
        let other = ServerLink(host: "other.test", kept: "another")
        session.connect(other)
        session.anotherAnswers(on: joined)
        #expect(session.link == other && session.strange == nil)
        // A device taken back is told that, whoever answered before.
        session.playBegan()
        session.anotherAnswers(on: other)
        session.part(from: other, left: left)
        session.playEnded()
        #expect(session.parted == left && session.strange == nil)
        session.playBegan()
        session.playEnded()
        #expect(session.parted == left && session.strange == nil)
    }

    @Test func forgettingForgetsAServerThatTookTheDeviceBackToo() {
        let store = MemoryServerLinkStore(holding: left)
        let session = SessionModel(store: store, log: RecordingLog())
        session.forget()
        #expect(session.parted == nil && store.load() == nil)
    }
}
