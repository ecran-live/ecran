import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The page of a server with no owner yet: its word typed, proved, and
/// what the app is handed to show next.
@MainActor
@Suite struct FirstStartModelTests {
    private nonisolated static let written = "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723"
    private nonisolated static let store = UUID(uuidString: "5E1F0000-0000-8000-8000-000000000001")!
    private nonisolated static let link = ServerLink(host: "10.0.0.2", kept: "kept")
    private nonisolated static let pages = ServerPages(name: "Ecran", address: URL(string: "https://10.0.0.2:32726/")!, heldTo: [1, 2, 3], store: store)

    /// A server that is what the test says it is.
    private final class Way: FirstStarting, @unchecked Sendable {
        private let lock = NSLock()
        private var states: [FirstStartState]
        private let fault: FirstStartFault?
        let words = Recorder<FirstStartWord>()
        let asked = Counter()

        init(fault: FirstStartFault? = nil, states: [FirstStartState] = [.open]) {
            self.fault = fault
            self.states = states
        }

        func state(at address: ServerAddress) async throws -> FirstStartState {
            asked.bump()
            return lock.withLock { states.count > 1 ? states.removeFirst() : states[0] }
        }

        func start(at address: ServerAddress, named name: String?, word: FirstStartWord) async throws -> ServerLink {
            words.add(word)
            if let fault { throw fault }
            return FirstStartModelTests.link
        }

        func page(for word: FirstStartWord, of pages: ServerPages) -> ServerPages {
            ServerPages(name: pages.name, address: URL(string: "https://10.0.0.2:32726/?word=\(word.written)")!, heldTo: pages.heldTo, store: pages.store)
        }
    }

    private func model(_ way: Way, stands: FirstStartState = .open, log: RecordingLog = RecordingLog(), phrases: Phrasebook = .english,
                       pause: @escaping @Sendable () async throws -> Void = {}) -> FirstStartModel {
        let server = FindServerModel.Chosen(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", stands: stands)
        return FirstStartModel(server: server, firstStart: way, pages: { _ in Self.pages }, log: log, phrases: phrases, pause: pause)
    }

    /// A slip of the hand costs no try: nothing is asked with what is no
    /// whole word.
    @Test func nothingIsAskedWithWhatIsNoWholeWord() async {
        let way = Way(), model = model(way)
        for typed in ["", "ABCD", "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-672", "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6721"] {
            model.typed = typed
            #expect(!model.isWhole && !model.canContinue)
            #expect(await model.go() == nil)
        }
        #expect(way.words.all.isEmpty && model.problem == nil)
        #expect(model.says == Phrasebook.english.setup.typeTheServersWord)
    }

    @Test func aWordProvedHandsOnTheServerAndThePageItsOwnerIsMadeAt() async throws {
        let way = Way(), log = RecordingLog(), model = model(way, log: log)
        model.typed = "abcd efgh 2345 6723 abcd efgh 2345 6723"
        #expect(model.isWhole && model.canContinue)
        let joined = try #require(await model.go())
        #expect(joined.link == Self.link)
        #expect(joined.pages?.address.absoluteString == "https://10.0.0.2:32726/?word=\(Self.written)")
        #expect(joined.pages?.heldTo == Self.pages.heldTo && joined.pages?.store == Self.pages.store)
        #expect(way.words.all.map(\.plain) == ["ABCDEFGH23456723ABCDEFGH23456723"])
        // The word is in nothing that is kept: the field is emptied, and no line has it.
        #expect(model.typed.isEmpty && model.problem == nil && !model.isAsking)
        #expect(log.lines.allSatisfy { !$0.uppercased().contains("ABCD") && !$0.contains("2345") })
    }

    @Test func whatWasPastedTakesTheFieldsPlace() {
        let model = model(Way())
        model.typed = "ABCD"
        model.paste("  \(Self.written)\n")
        #expect(model.typed == Self.written && model.canContinue)
        model.paste(String(repeating: "A", count: 500))
        #expect(model.typed.count == 64 && !model.canContinue)
    }

    @Test func aWordThatIsNotTheServersSaysOneSentenceForBothAndStaysInTheField() async {
        let way = Way(fault: .notTheWord), model = model(way)
        model.typed = Self.written
        #expect(await model.go() == nil)
        #expect(model.problem == "That is not this server's word, or something else answered in its place. Nothing more was sent.")
        #expect(model.typed == Self.written && model.state == .open && model.canContinue)
    }

    @Test func aServerThatTakesNoWordSaysSoAndIsAskedWhereItStands() async {
        let way = Way(fault: .takesNoWord, states: [.closed]), model = model(way)
        model.typed = Self.written
        #expect(await model.go() == nil)
        #expect(model.problem == "This server takes no word now. Start it again for a new one.")
        #expect(model.state == .closed && !model.canContinue && way.asked.value == 1)
        #expect(model.says == Phrasebook.english.setup.takesNoWordNow)
    }

    @Test func aServerThatDidNotAnswerIsSaidByItsNameAndTheWordMayBeProvedAgain() async {
        let model = model(Way(fault: .noAnswer), phrases: .romanian)
        model.typed = Self.written
        #expect(await model.go() == nil)
        #expect(model.problem == "Ecran nu a răspuns. Încearcă din nou.")
        #expect(model.canContinue)
    }

    /// One that was closed takes a word again once it was started again,
    /// and one made somebody's elsewhere shows its code: the page asks by
    /// itself.
    @Test func whileThePageShowsTheServerIsAskedWhereItStands() async {
        let turns = Counter()
        let way = Way(states: [.closed, .open, .owned])
        let model = model(way, stands: .closed) {
            if turns.bump() > 3 { throw CancellationError() }
        }
        model.typed = Self.written
        #expect(!model.canContinue)
        await model.watch()
        #expect(way.asked.value == 3 && model.state == .owned)
        #expect(!model.canContinue)
    }

    @Test func aDeviceThatShowsNoPageIsHandedNone() async throws {
        let server = FindServerModel.Chosen(address: try ServerAddress(typed: "10.0.0.2"), name: nil, stands: .open)
        let model = FirstStartModel(server: server, firstStart: Way(), log: RecordingLog())
        model.typed = Self.written
        let joined = try #require(await model.go())
        #expect(joined.link == Self.link && joined.pages == nil)
    }
}
