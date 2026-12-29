import Domain
import Foundation

/// "My List" in the app's preferences, on this device: the titles
/// themselves, so that the row is drawn without asking anybody, each
/// with when it was put on. `scope` keeps one profile's apart from
/// another's; nil is the first profile's.
///
/// The newest `limit` are kept: the one put on longest ago leaves when
/// one more is put on (a title is about 400 bytes of tvOS's 500 KB).
///
/// **The order of the list is that of its moments**, the one put on last
/// first: a server that keeps the list for every device of the same
/// people has the same order by the same rule. A list that was kept
/// before a moment was kept with a title is given moments the first time
/// it is read, a second apart, in the order it had.
///
/// It is read every time: two of these over the same key (a title's
/// page, the home page) cannot drift apart.
public final class DefaultsMyList: MyList, @unchecked Sendable {
    static let key = "myList"

    private let defaults: UserDefaults
    private let key: String
    private let limit: Int
    private let now: @Sendable () -> Date
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard, scope: String? = nil, limit: Int = 100,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.defaults = defaults
        self.limit = limit
        self.now = now
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
    }

    public func titles() -> [Title] {
        lock.withLock { read().map(\.title) }
    }

    public func entries() -> [ListEntry] {
        lock.withLock { read() }
    }

    public func contains(_ titleID: String) -> Bool {
        lock.withLock { read().contains { $0.title.id == titleID } }
    }

    public func add(_ title: Title) {
        lock.withLock {
            var entries = read().filter { $0.title.id != title.id }
            // The first, whatever this device's clock did since the last
            // one was put on.
            let at = max(now(), entries.first.map { $0.at.addingTimeInterval(0.001) } ?? .distantPast)
            entries.insert(ListEntry(title: title, at: at), at: 0)
            write(entries)
        }
    }

    public func put(_ entry: ListEntry) {
        lock.withLock {
            var entries = read()
            if let here = entries.first(where: { $0.title.id == entry.title.id }), here.at >= entry.at { return }
            entries.removeAll { $0.title.id == entry.title.id }
            entries.append(entry)
            write(entries)
        }
    }

    public func remove(_ titleID: String) {
        lock.withLock {
            let entries = read()
            let left = entries.filter { $0.title.id != titleID }
            if left.count != entries.count { write(left) }
        }
    }

    public func forgetAll() {
        lock.withLock { defaults.removeObject(forKey: key) }
    }

    // How it is written: a title as the history has it, and beside its
    // members when it was put on. Nothing outside this file sees it.

    private struct Kept: Codable {
        let title: TitleWire
        let at: Double?

        enum CodingKeys: CodingKey { case at }

        init(_ entry: ListEntry) {
            title = TitleWire(entry.title)
            at = entry.at.timeIntervalSince1970
        }

        init(from decoder: any Decoder) throws {
            title = try TitleWire(from: decoder)
            at = try? decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(Double.self, forKey: .at)
        }

        func encode(to encoder: any Encoder) throws {
            try title.encode(to: encoder)
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(at, forKey: .at)
        }
    }

    /// A title that does not decode is dropped; anything else under the
    /// key is read as an empty list.
    private struct Lenient: Decodable {
        let kept: Kept?
        init(from decoder: any Decoder) throws { kept = try? Kept(from: decoder) }
    }

    /// The one put on last first. Whoever calls it holds the lock.
    private func read() -> [ListEntry] {
        guard let data = defaults.data(forKey: key), let found = try? JSONDecoder().decode([Lenient].self, from: data) else { return [] }
        let kept = found.compactMap(\.kept)
        guard kept.contains(where: { $0.at == nil }) else {
            return kept.map { ListEntry(title: $0.title.title, at: Date(timeIntervalSince1970: $0.at ?? 0)) }
        }
        // Kept before a title had a moment: each is given one now, a
        // second apart in the order the list had, once.
        let moment = now()
        let entries = kept.enumerated().map { index, one in
            ListEntry(title: one.title.title, at: one.at.map(Date.init(timeIntervalSince1970:)) ?? moment.addingTimeInterval(-Double(index)))
        }
        return write(entries)
    }

    /// Writes the newest `limit`, the one put on last first, and answers
    /// them. Whoever calls it holds the lock.
    @discardableResult
    private func write(_ entries: [ListEntry]) -> [ListEntry] {
        // Stable: two of one moment stay as they were.
        var ordered = entries.enumerated().sorted { a, b in a.element.at != b.element.at ? a.element.at > b.element.at : a.offset < b.offset }.map(\.element)
        if ordered.count > limit { ordered.removeLast(ordered.count - limit) }
        if ordered.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(try? JSONEncoder().encode(ordered.map(Kept.init)), forKey: key)
        }
        return ordered
    }
}
