import Domain
import Observation
import Phrasebook

/// From "play this" to a file to play: asks the server what it has for
/// the film or episode and takes a version (`VersionChoice`), so that
/// nobody has to pick a release to watch something. And when the
/// version it took does not start, it takes another.
@MainActor
@Observable
public final class LaunchModel {
    public enum State: Equatable, Sendable {
        /// Asking the server.
        case finding
        /// Asking it again, for a version other than the ones that did
        /// not start.
        case findingAnother
        case ready(PlaybackRequest)
        /// The server answered, with nothing this app can play.
        case nothing
        /// Each version tried was given its time, and none started.
        case noneStarted(tried: Int)
        /// The server could not be asked; the sentence says why.
        case failed(String)
    }

    public let intent: PlayIntent
    public private(set) var state = State.finding

    private let source: any StreamSource
    private let history: any WatchHistory
    private let log: any EventLog
    private var hasRun = false
    /// The versions that were given their time in this play and did
    /// not start. A file is told from another by its key: its address
    /// is new in every list.
    private var notStarting: [FileKey] = []

    /// This many versions are given their time before the app stops and
    /// says so: after that it is the server or the link, not a version.
    static let versionsTried = 3

    private let phrases: Phrasebook

    public init(intent: PlayIntent, source: any StreamSource, history: any WatchHistory, log: any EventLog,
                phrases: Phrasebook = .english) {
        self.phrases = phrases
        self.intent = intent
        self.source = source
        self.history = history
        self.log = log
    }

    /// Once; `retry` asks again.
    public func run() async {
        guard !hasRun else { return }
        hasRun = true
        await find()
    }

    /// "Try again", pressed. After every version tried had failed to
    /// start, all of them are in the running again.
    public func retry() async {
        guard !isFinding else { return }
        if case .noneStarted = state { notStarting = [] }
        state = notStarting.isEmpty ? .finding : .findingAnother
        await find()
    }

    /// The app took this version itself, so it is the app's to change.
    /// One chosen by hand on the Versions page is somebody's choice,
    /// and a file by its address has no other.
    public var changesVersionItself: Bool {
        intent.row == nil || intent.rowWasPrepared
    }

    /// The version that plays got nothing in its time
    /// (`PlayerModel.didNotStart`). Where the app took it itself, the
    /// server is asked again and the next version in its order is
    /// taken, the ones that did not start left out. Otherwise nothing
    /// changes: that play goes on waiting, and its screen says so.
    public func tryAnother(than request: PlaybackRequest) async {
        guard state == .ready(request), changesVersionItself else { return }
        notStarting.append(request.fileKey)
        let version = "\(request.row.resolution ?? "?") \(request.row.release)"
        guard notStarting.count < Self.versionsTried else {
            log.note("launch \(intent.heading): \(version) did not start either; \(notStarting.count) versions tried, no more are")
            state = .noneStarted(tried: notStarting.count)
            return
        }
        log.note("launch \(intent.heading): \(version) did not start; the server is asked for another version")
        state = .findingAnother
        await find()
    }

    private var isFinding: Bool {
        state == .finding || state == .findingAnother
    }

    private func find() async {
        // A version that came with the play is taken as it is, until it
        // has not started.
        if notStarting.isEmpty, let row = intent.row {
            log.note(intent.rowWasPrepared
                ? "launch \(intent.heading): the version taken for it while the episode before it played; the server is not asked again"
                : "launch \(intent.heading): the version was chosen by hand")
            state = .ready(request(playing: row))
            return
        }
        var exact: String?
        let outcome = await Loadable.outcome(in: phrases.failures, exactly: { exact = $0 }) { [source, intent] in
            try await source.rows(for: intent.playable)
        }
        switch outcome {
        case .loaded(let rows):
            let left = rows.filter { !notStarting.contains(FileKey(playable: intent.playable, row: $0)) }
            guard let choice = VersionChoice.pick(from: left, preferring: VersionChoice.lastRelease(for: intent, in: history)) else {
                if notStarting.isEmpty {
                    log.note("launch \(intent.heading): nothing to play among \(rows.count) row(s) from the server")
                    state = .nothing
                } else {
                    log.note("launch \(intent.heading): no other version among \(rows.count) row(s) from the server")
                    state = .noneStarted(tried: notStarting.count)
                }
                return
            }
            let leftOut = notStarting.isEmpty ? "" : "; \(notStarting.count) that did not start left out"
            log.note("launch \(intent.heading): \(choice.row.resolution ?? "?") \(choice.row.release) (\(choice.why.rawValue), of \(rows.count)\(leftOut))")
            state = .ready(request(playing: choice.row))
        case .failed(let why):
            log.note("launch \(intent.heading) failed: \(exact ?? why)")
            state = .failed(why)
        case nil, .idle, .loading:
            // Cancelled: the page went away.
            hasRun = false
        }
    }

    private func request(playing row: StreamRow) -> PlaybackRequest {
        // A file played by its address has no title any screen could show.
        let known = Title.isServable(id: intent.title.id)
        return PlaybackRequest(playable: intent.playable, row: row, heading: intent.heading,
                               title: known ? intent.title : nil, episode: known ? intent.episode : nil,
                               fromStart: intent.fromStart, attempt: notStarting.count + 1)
    }
}
