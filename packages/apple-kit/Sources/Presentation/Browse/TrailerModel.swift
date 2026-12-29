import Domain
import Foundation
import Observation

/// The trailer in a browse page's large picture: which one plays there,
/// and when.
///
/// A title's trailer plays, without sound, once the focus has rested on
/// the title for a moment; while the remote moves along a row nothing
/// is asked for. It plays once: when it ends, or cannot be played, the
/// artwork is back until the focus has been somewhere else. A title
/// whose trailer is not known here (one read back from what this device
/// kept) has the catalogue asked for it, after the same moment.
///
/// What plays it is the view's; this model only says what, and hears
/// how it went.
@MainActor
@Observable
public final class TrailerModel {
    /// What the large picture plays; nil: its artwork.
    public private(set) var playing: Trailer?

    private let source: any TrailerSource
    private let catalogue: any Catalogue
    private let log: any EventLog
    private let glance: @Sendable () async -> Void
    private let rest: @Sendable () async -> Void
    /// The title the large picture shows, as the page says it.
    @ObservationIgnored private var preview: Title?
    /// The page is on the screen: no page is over it, and its tab is the one open.
    @ObservationIgnored private var onScreen = false
    /// The title a trailer is waited for or plays for; nil off the screen.
    @ObservationIgnored private var shown: String?
    @ObservationIgnored private(set) var waiting: Task<Void, Never>?

    /// How long the focus rests on a title before its trailer plays:
    /// first `glances`, after which the server is told that the trailer
    /// is about to be wanted (a title merely passed along a row has
    /// nothing asked of anybody), then `rests` more.
    public static let glances: Duration = .milliseconds(600)
    public static let rests: Duration = .milliseconds(1900)

    /// `glance`, `rest`: the two waits before a trailer plays (the tests' own).
    public init(source: any TrailerSource, catalogue: any Catalogue, log: any EventLog,
                glance: @escaping @Sendable () async -> Void = { try? await Task.sleep(for: TrailerModel.glances) },
                rest: @escaping @Sendable () async -> Void = { try? await Task.sleep(for: TrailerModel.rests) }) {
        self.source = source
        self.catalogue = catalogue
        self.log = log
        self.glance = glance
        self.rest = rest
    }

    /// The large picture shows this title now; nil: none yet.
    public func show(_ title: Title?) {
        preview = title
        settle()
    }

    /// The page came onto the screen, or left it (a page is over it, or
    /// another tab is open): nothing plays meanwhile, and nothing is
    /// asked for. What its picture shows can still change under a page
    /// (its rows arriving under a play that a launch opened; seen in
    /// the simulator): that alone starts no trailer.
    public func page(isOnScreen: Bool) {
        onScreen = isOnScreen
        settle()
    }

    private func settle() {
        let title = onScreen ? preview : nil
        guard title?.id != shown else { return }
        shown = title?.id
        waiting?.cancel()
        waiting = nil
        if let cut = playing {
            playing = nil
            log.note("trailer: \(cut.titleID) stopped: \(title == nil ? "the page is not on the screen" : "the focus moved on")")
        }
        guard let title else { return }
        waiting = Task { [glance, rest, catalogue, source, weak self] in
            await glance()
            guard !Task.isCancelled else { return }
            // The focus stayed: the server starts on the file now, two
            // seconds before it is played. Not waited for.
            if title.trailer != nil {
                Task { await source.prepare([title], soon: true) }
            }
            await rest()
            guard !Task.isCancelled else { return }
            var named = title
            if title.trailer == nil, let known = try? await catalogue.detail(of: title).title {
                named = known
            }
            guard !Task.isCancelled, let self, self.shown == title.id else { return }
            guard let trailer = source.trailer(of: named) else {
                self.log.note("trailer: none named for \(title.id)")
                return
            }
            self.playing = trailer
            self.log.note("trailer: \(title.id) asked for, after the focus rested on it")
        }
    }

    public enum Outcome: Sendable {
        /// Its picture came, and it played to its end.
        case played
        /// The server had none to give, or it could not be played.
        case failed
    }

    /// The player's word on the trailer it was given.
    public func ended(_ trailer: Trailer, _ outcome: Outcome) {
        guard playing == trailer else { return }
        playing = nil
        log.note(outcome == .played ? "trailer: \(trailer.titleID) played to its end"
            : "trailer: \(trailer.titleID) did not play; the artwork stays")
    }
}
