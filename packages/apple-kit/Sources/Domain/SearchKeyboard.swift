/// Which keyboard the search is typed on.
public enum SearchKeyboard: String, CaseIterable, Hashable, Sendable {
    /// The app's own keys, in a typewriter's order: q w e r t y.
    case qwerty
    /// The Apple TV's own keyboard, in the alphabet's order. Only it
    /// can be dictated to, or typed on from an iPhone.
    case system

    /// Until somebody chooses otherwise.
    public static let standard = SearchKeyboard.qwerty
}
