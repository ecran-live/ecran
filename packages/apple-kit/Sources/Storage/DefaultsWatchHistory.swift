import Domain
import Foundation

/// The watch history in the app's preferences, on this Apple TV only
/// (no shared history). tvOS gives an app no more durable
/// place, and allows these 500 KB: the newest `limit` entries are kept
/// and the oldest dropped.
///
/// Positions kept before there was a history (the earlier resume store)
/// are still read, as entries that know where to resume and nothing
/// else: no name, no picture. A screen that lists them asks the
/// catalogue what they are.
///
/// `scope` keeps one history apart from another under the same
/// preferences (one per profile); nil is the history the app kept before
/// there were profiles, and the only one with old positions.
public final class DefaultsWatchHistory: WatchHistory, @unchecked Sendable {
    static let key = "watchHistory"
    static let legacyKey = "resumePositions"

    private let defaults: UserDefaults
    private let key: String
    private let legacyKey: String?
    private let limit: Int
    private let lock = NSLock()
    /// Newest first.
    private var kept: [WatchEntry]

    public init(defaults: UserDefaults = .standard, scope: String? = nil, limit: Int = 200) {
        self.defaults = defaults
        self.limit = limit
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
        legacyKey = scope == nil ? Self.legacyKey : nil
        kept = HistoryWire.entries(from: defaults.data(forKey: key))
    }

    public func entries() -> [WatchEntry] {
        let (kept, old) = lock.withLock { (self.kept, legacy()) }
        let known = Set(kept.map(\.playable))
        let added = old.filter { !known.contains($0.playable) }
        return added.isEmpty ? kept : (kept + added).sorted { $0.at > $1.at }
    }

    public func entry(of playable: Playable) -> WatchEntry? {
        lock.withLock { kept.first { $0.playable == playable } ?? legacy().first { $0.playable == playable } }
    }

    public func record(_ entry: WatchEntry) {
        lock.withLock {
            kept.removeAll { $0.playable == entry.playable }
            kept.insert(entry, at: 0)
            kept.sort { $0.at > $1.at }
            if kept.count > limit { kept.removeLast(kept.count - limit) }
            write()
        }
    }

    public func forget(_ playable: Playable) {
        lock.withLock {
            kept.removeAll { $0.playable == playable }
            write()
            guard let legacyKey else { return }
            var legacy = defaults.dictionary(forKey: legacyKey) ?? [:]
            if legacy.removeValue(forKey: HistoryWire.name(of: playable)) != nil {
                defaults.set(legacy, forKey: legacyKey)
            }
        }
    }

    public func forgetAll() {
        lock.withLock {
            kept = []
            defaults.removeObject(forKey: key)
            if let legacyKey { defaults.removeObject(forKey: legacyKey) }
        }
    }

    /// Under the lock.
    private func write() {
        defaults.set(HistoryWire.data(of: kept), forKey: key)
    }

    /// `[name: [position, kept at]]`, as the earlier resume store wrote it.
    private func legacy() -> [WatchEntry] {
        guard let legacyKey, let stored = defaults.dictionary(forKey: legacyKey) as? [String: [Double]] else { return [] }
        return stored.compactMap { name, pair in
            guard pair.count == 2, let playable = HistoryWire.playable(named: name) else { return nil }
            return WatchEntry(playable: playable, position: pair[0], duration: 0, at: Date(timeIntervalSince1970: pair[1]))
        }
    }
}
