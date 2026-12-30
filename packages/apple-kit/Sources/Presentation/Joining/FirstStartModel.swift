import Domain
import Observation
import Phrasebook

/// The page of a server that has no owner yet: its word is typed here, and
/// proved to the server and by it. The proof that holds pairs this device,
/// and the server's own page, where its owner's password is chosen, is
/// what the app shows next.
///
/// **The word goes from the field into the proof and into the one address
/// the server's page is opened at, and into nothing that is kept**: no
/// line of the log has it, and the field is emptied once it was proved.
/// The password is typed into the server's page, and is no part of this.
///
/// A device that shows no page has the same model for what it says in the
/// word's place: where the server stands, asked again by itself.
@MainActor
@Observable
public final class FirstStartModel {
    /// What a word that was proved leaves: the server this device is
    /// paired with, and its pages, beginning where its owner is made. No
    /// pages where the app shows none.
    public struct Joined: Equatable, Sendable {
        public let link: ServerLink
        public let pages: ServerPages?
    }

    /// What the field holds.
    public var typed = ""
    /// Where the server stands, as it last said: a page shows the code in
    /// this one's place once it is `owned`.
    public private(set) var state: FirstStartState
    /// The word is being proved.
    public private(set) var isAsking = false
    /// Why the last word made the server nobody's.
    public private(set) var problem: String?

    public let server: FindServerModel.Chosen

    private let firstStart: any FirstStarting
    private let pages: @Sendable (ServerLink) -> ServerPages?
    private let log: any EventLog
    private let phrases: Phrasebook
    private let pause: @Sendable () async throws -> Void
    private var joined = false

    /// `pages`: the pages of a server that was just paired with, as the
    /// app's ways to it hand them.
    public init(server: FindServerModel.Chosen, firstStart: any FirstStarting, pages: @escaping @Sendable (ServerLink) -> ServerPages? = { _ in nil },
                log: any EventLog, phrases: Phrasebook = .english,
                pause: @escaping @Sendable () async throws -> Void = { try await Task.sleep(for: .seconds(5)) }) {
        self.server = server
        self.firstStart = firstStart
        self.pages = pages
        self.log = log
        self.phrases = phrases
        self.pause = pause
        state = server.stands
    }

    /// What the page says under its heading: what to type, or that the
    /// server takes no word.
    public var says: String { state == .closed ? phrases.setup.takesNoWordNow : phrases.setup.typeTheServersWord }

    /// The field holds a whole word. A slip of the hand is caught here: an
    /// ask made with any word is one of the server's few tries.
    public var isWhole: Bool { FirstStartWord(typed: typed) != nil }

    /// Whether the word may be proved now.
    public var canContinue: Bool { isWhole && !isAsking && state == .open }

    /// What was pasted takes the field's place.
    public func paste(_ pasted: String) {
        typed = String(pasted.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2 * FirstStartWord.characters))
    }

    /// For as long as the page shows: the server is asked where it stands
    /// every few seconds, so that one that was started again takes a word
    /// again, and one that was made somebody's elsewhere shows its code.
    public func watch() async {
        while !Task.isCancelled, !joined {
            do {
                try await pause()
            } catch {
                return
            }
            guard !isAsking, !joined, let now = try? await firstStart.state(at: server.address), now != state else { continue }
            log.note("first start: \(server.address.shown) says that it is \(now)")
            state = now
            if now == .open { problem = nil }
        }
    }

    /// The word in the field is proved. Nil where it made the server
    /// nobody's, and the page says why (`problem`).
    public func go() async -> Joined? {
        guard canContinue, let word = FirstStartWord(typed: typed) else { return nil }
        isAsking = true
        problem = nil
        defer { isAsking = false }
        do {
            let link = try await firstStart.start(at: server.address, named: server.name, word: word)
            joined = true
            typed = ""
            return Joined(link: link, pages: pages(link).map { firstStart.page(for: word, of: $0) })
        } catch is CancellationError {
            return nil
        } catch {
            switch error as? FirstStartFault ?? .noAnswer {
            case .notTheWord:
                problem = phrases.setup.notTheServersWord
            case .takesNoWord:
                // It may have its owner by now, or be started again later:
                // it is asked, and says which.
                problem = phrases.setup.takesNoWordNow
                if let now = try? await firstStart.state(at: server.address), now != .open { state = now }
            case .noAnswer:
                problem = phrases.setup.didNotAnswer(server.called)
            }
            return nil
        }
    }
}
