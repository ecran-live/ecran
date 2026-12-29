import Domain
import Foundation

/// The home screen's row in the preferences the app shares with its
/// Top Shelf extension (an App Group): the one thing the two have in
/// common. The app writes it, the extension reads it, and neither is
/// running because the other is.
///
/// `changed`: told after a row that differs was left, for the app to
/// tell the system that the home screen is to be drawn again.
public final class GroupTopShelf: TopShelfStore, @unchecked Sendable {
    /// The group both targets' entitlements name. A build says which in
    /// its bundle's `AppGroup` (the app's and the extension's alike):
    /// the identifiers of a build signed by another team begin with
    /// that team's own prefix. Where no bundle says, the project's own.
    public static let group = (Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String)
        .flatMap { $0.isEmpty ? nil : $0 } ?? "group.live.ecran.app"
    static let key = "topShelf"

    private let defaults: UserDefaults?
    private let changed: @Sendable () -> Void
    private let lock = NSLock()

    /// `defaults` nil: the group's own. On tvOS a build signed without
    /// the group has no such preferences (`isShared` is false): nothing
    /// is kept, nothing is read, and the home screen shows the app's
    /// plain picture. (A Mac gives any process a container for any
    /// group: the tests always pass preferences of their own.)
    public init(defaults: UserDefaults? = nil, changed: @escaping @Sendable () -> Void = {}) {
        if let defaults {
            self.defaults = defaults
        } else if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.group) != nil {
            self.defaults = UserDefaults(suiteName: Self.group)
        } else {
            self.defaults = nil
        }
        self.changed = changed
    }

    /// The app and the extension read the same preferences.
    public var isShared: Bool { defaults != nil }

    public func shelf() -> TopShelf? {
        lock.withLock { read() }
    }

    @discardableResult
    public func leave(_ shelf: TopShelf) -> Bool {
        let differs: Bool = lock.withLock {
            guard let defaults, read() != shelf else { return false }
            defaults.set(try? JSONEncoder().encode(Wire(shelf)), forKey: Self.key)
            return true
        }
        if differs { changed() }
        return differs
    }

    private func read() -> TopShelf? {
        guard let data = defaults?.data(forKey: Self.key) else { return nil }
        return (try? JSONDecoder().decode(Wire.self, from: data))?.shelf
    }

    /// How the row is written. Nothing outside this file sees this
    /// shape. A card that does not decode, or opens nothing the app
    /// knows, is dropped.
    private struct Wire: Codable {
        struct Card: Codable {
            var opens: URL
            var line: String
            var picture: URL?
            var fraction: Double?
        }

        struct Lenient: Codable {
            let card: Card?
            init(_ card: Card) { self.card = card }
            init(from decoder: Decoder) throws { card = try? Card(from: decoder) }
            func encode(to encoder: Encoder) throws { try card?.encode(to: encoder) }
        }

        var heading: String
        var shape: String
        var cards: [Lenient]

        init(_ shelf: TopShelf) {
            heading = shelf.heading
            shape = shelf.shape.rawValue
            cards = shelf.cards.compactMap { card in
                card.opens.url.map { Lenient(Card(opens: $0, line: card.line, picture: card.picture, fraction: card.fraction)) }
            }
        }

        var shelf: TopShelf {
            TopShelf(heading: heading, shape: TopShelf.Shape(rawValue: shape) ?? .wide, cards: cards.compactMap { kept in
                guard let card = kept.card, let opens = AppLink(url: card.opens) else { return nil }
                return TopShelfCard(opens: opens, line: card.line, picture: card.picture, fraction: card.fraction)
            })
        }
    }
}
