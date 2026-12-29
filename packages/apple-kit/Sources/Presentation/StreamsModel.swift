import Domain
import Observation
import Phrasebook

/// The rows the server has for one film or episode, in the server's
/// order, less the ones this app does not offer (`StreamRow.isOffered`).
@MainActor
@Observable
public final class StreamsModel {
    public let playable: Playable
    public private(set) var state: Loadable<[StreamRow]> = .idle

    private let source: any StreamSource
    private let log: any EventLog
    private let phrases: Phrasebook

    public init(playable: Playable, source: any StreamSource, log: any EventLog, phrases: Phrasebook = .english) {
        self.phrases = phrases
        self.playable = playable
        self.source = source
        self.log = log
    }

    /// Loads once; the page coming back into view does not ask the server
    /// again (each list costs it a search and a warm-up).
    public func loadIfNeeded() async {
        guard state.isIdle else { return }
        await load()
    }

    public func load() async {
        state = .loading
        var received = 0
        var exact: String?
        let outcome = await Loadable.outcome(in: phrases.failures, exactly: { exact = $0 }) { [source, playable] in
            let rows = try await source.rows(for: playable)
            received = rows.count
            return rows.filter(\.isOffered)
        }
        guard let outcome else {
            state = .idle
            return
        }
        state = outcome
        switch outcome {
        case .loaded(let rows):
            log.note("rows for \(Self.words(for: playable)): \(rows.count) offered of \(received) from the server"
                + (rows.first.map { "; top: \($0.resolution ?? "?") \($0.release)" } ?? ""))
        case .failed(let why):
            log.note("rows for \(Self.words(for: playable)) failed: \(exact ?? why)")
        case .idle, .loading:
            break
        }
    }

    private static func words(for playable: Playable) -> String {
        switch playable {
        case .film(let titleID): return "film \(titleID)"
        case .episode(let seriesID, let season, let number): return "series \(seriesID) S\(season)E\(number)"
        }
    }
}
