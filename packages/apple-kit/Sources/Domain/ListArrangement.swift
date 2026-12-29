import Foundation

/// How the page of a whole list shows it: in which order, and which
/// kind of title. It says nothing of what is on the list (`MyList`).
public struct ListArrangement: Hashable, Sendable {
    public enum Order: String, CaseIterable, Hashable, Sendable {
        /// The one added last first: the list's own order.
        case added
        /// By name, as a shelf would have them: "The Body" under B.
        case name
    }

    public enum Kinds: String, CaseIterable, Hashable, Sendable {
        case all, series, films
    }

    public var order: Order
    public var kinds: Kinds

    public init(order: Order = .added, kinds: Kinds = .all) {
        self.order = order
        self.kinds = kinds
    }

    /// Until somebody chooses otherwise: everything, the newest first.
    public static let standard = ListArrangement()
}
