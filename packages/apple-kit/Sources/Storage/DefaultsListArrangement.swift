import Domain
import Foundation

/// How the page of the whole list was left, in the app's preferences,
/// on this Apple TV only. `scope` keeps one profile's apart from
/// another's; nil is the first profile's.
public final class DefaultsListArrangement: ListArrangementStore, @unchecked Sendable {
    static let key = "myListPage"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, scope: String? = nil) {
        self.defaults = defaults
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
    }

    /// Anything else under the key is read as nothing chosen.
    public func arrangement() -> ListArrangement {
        guard let kept = defaults.dictionary(forKey: key) else { return .standard }
        return ListArrangement(
            order: (kept["order"] as? String).flatMap(ListArrangement.Order.init(rawValue:)) ?? ListArrangement.standard.order,
            kinds: (kept["kinds"] as? String).flatMap(ListArrangement.Kinds.init(rawValue:)) ?? ListArrangement.standard.kinds)
    }

    /// The standard one is kept as nothing at all.
    public func keep(_ arrangement: ListArrangement) {
        guard arrangement != .standard else { return forget() }
        defaults.set(["order": arrangement.order.rawValue, "kinds": arrangement.kinds.rawValue], forKey: key)
    }

    public func forget() {
        defaults.removeObject(forKey: key)
    }
}
