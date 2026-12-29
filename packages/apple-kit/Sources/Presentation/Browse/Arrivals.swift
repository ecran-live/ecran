import Domain
import Foundation

/// Finds out which of the titles somebody waits for have come ("Tell
/// me when it is here"). The server is asked what it
/// knows of them, which also tells it to go on looking for them; one
/// it says is here moves from the waited to the arrived, which the
/// home page leads with.
///
/// It is asked at a return to the home page, and at most once in ten
/// minutes: the server itself looks for a missing title twice a day.
/// A server that cannot be asked, or has no such route, changes
/// nothing: the titles go on being waited for.
///
/// A title that came is no longer missing for the pages of this run
/// (`MissingTitles`).
@MainActor
public final class Arrivals {
    private let waitList: any WaitList
    private let releases: any ReleaseSource
    private let missing: MissingTitles?
    private let log: any EventLog
    private let now: @MainActor () -> Date
    private var askedAt: Date?
    private var askedFor: [String] = []
    private var isAsking = false

    /// The server is asked again no sooner than this, for the same titles.
    public static let askEvery: TimeInterval = 600

    public init(waitList: any WaitList, releases: any ReleaseSource, missing: MissingTitles? = nil,
                log: any EventLog, now: @escaping @MainActor () -> Date = { Date() }) {
        self.waitList = waitList
        self.releases = releases
        self.missing = missing
        self.log = log
        self.now = now
    }

    /// Asks the server about what is waited for, where it is time to.
    /// With nothing waited for, nobody is asked.
    public func look() async {
        let ids = waitList.waiting().map(\.id)
        guard !ids.isEmpty, !isAsking else { return }
        // A title asked for since the last time is said at once: the
        // server begins to look for it.
        if let askedAt, ids == askedFor, now().timeIntervalSince(askedAt) < Self.askEvery { return }
        isAsking = true
        defer { isAsking = false }
        guard let known = try? await releases.here(ids) else {
            log.note("waiting: the server could not be asked about \(ids.count) title(s) waited for")
            return
        }
        askedAt = now()
        askedFor = ids
        let here = Set(known.filter(\.value).keys)
        guard !here.isEmpty else { return }
        missing?.came(here)
        let came = waitList.came(here)
        if !came.isEmpty {
            log.note("waiting: here now: \(came.map(\.id).joined(separator: ", ")) (\(waitList.waiting().count) still waited for)")
        }
    }
}
