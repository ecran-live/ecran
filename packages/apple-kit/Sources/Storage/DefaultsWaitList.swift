import Domain
import Foundation

/// The titles somebody asked to be told of, in the app's preferences,
/// on this Apple TV only: two lists of the titles themselves, those
/// still waited for and those that came and were not looked at yet, so
/// that the row of the second is drawn without asking anybody. `scope`
/// keeps one profile's apart from another's; nil is the first
/// profile's.
///
/// The newest `limit` of each are kept: the one asked for longest ago
/// is no longer waited for when one more is asked for.
public final class DefaultsWaitList: WaitList, @unchecked Sendable {
    static let waitingKey = "waitingFor"
    static let arrivedKey = "arrived"

    private let stillWaited: KeptTitles
    private let cameAlready: KeptTitles
    private let limit: Int
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard, scope: String? = nil, limit: Int = 50) {
        self.limit = limit
        stillWaited = KeptTitles(defaults: defaults, key: scope.map { "\(Self.waitingKey).\($0)" } ?? Self.waitingKey)
        cameAlready = KeptTitles(defaults: defaults, key: scope.map { "\(Self.arrivedKey).\($0)" } ?? Self.arrivedKey)
    }

    public func waiting() -> [Title] {
        lock.withLock { stillWaited.read() }
    }

    public func arrived() -> [Title] {
        lock.withLock { cameAlready.read() }
    }

    public func isWaiting(for titleID: String) -> Bool {
        lock.withLock { stillWaited.read().contains { $0.id == titleID } }
    }

    public func wait(for title: Title) {
        lock.withLock {
            var titles = stillWaited.read().filter { $0.id != title.id }
            titles.insert(title, at: 0)
            if titles.count > limit { titles.removeLast(titles.count - limit) }
            stillWaited.write(titles)
            remove(title.id, from: cameAlready)
        }
    }

    public func stopWaiting(for titleID: String) {
        lock.withLock { remove(titleID, from: stillWaited) }
    }

    @discardableResult
    public func came(_ titleIDs: Set<String>) -> [Title] {
        lock.withLock {
            let titles = stillWaited.read()
            let came = titles.filter { titleIDs.contains($0.id) }
            guard !came.isEmpty else { return [] }
            stillWaited.write(titles.filter { !titleIDs.contains($0.id) })
            var arrived = came + cameAlready.read().filter { !titleIDs.contains($0.id) }
            if arrived.count > limit { arrived.removeLast(arrived.count - limit) }
            cameAlready.write(arrived)
            return came
        }
    }

    public func seen(_ titleID: String) {
        lock.withLock { remove(titleID, from: cameAlready) }
    }

    public func forgetAll() {
        lock.withLock {
            stillWaited.forget()
            cameAlready.forget()
        }
    }

    /// Under the lock.
    private func remove(_ titleID: String, from kept: KeptTitles) {
        let titles = kept.read()
        let left = titles.filter { $0.id != titleID }
        if left.count != titles.count { kept.write(left) }
    }
}
