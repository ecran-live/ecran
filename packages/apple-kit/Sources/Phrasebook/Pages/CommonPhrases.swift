/// What several screens say alike.
public protocol CommonPhrases: Sendable {
    var tryAgain: String { get }
    var cancel: String { get }
    var remove: String { get }
    /// "Size: Medium, on" for what is read aloud of a choice that is
    /// on; `label` alone says one that is off.
    func chosen(_ label: String) -> String
}
