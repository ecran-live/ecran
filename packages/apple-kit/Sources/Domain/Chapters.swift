import Foundation

/// One of the marks a file carries in itself: where a part of it begins,
/// and what whoever made the file called that part ("Intro", "Credits",
/// "Chapter 03"). Many files have none.
public struct Chapter: Equatable, Sendable {
    /// Seconds from the beginning of the file.
    public let start: Double
    public let name: String?

    public init(start: Double, name: String? = nil) {
        self.start = start
        self.name = name
    }

    /// The name as a rule compares it: in lower case, with nothing but
    /// letters and single spaces ("Opening-Titles" is "opening titles").
    /// A rule then asks for a name whole, never for a part of one.
    public var plainName: String? {
        name.map { String($0.lowercased().map { $0.isLetter ? $0 : " " }).split(separator: " ").joined(separator: " ") }
    }
}
