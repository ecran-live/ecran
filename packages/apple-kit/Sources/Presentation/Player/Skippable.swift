import Domain

/// A part of the file the screen offers to go past, and whose word it
/// is that the part is there.
struct Skippable: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case intro, recap
    }

    /// Who says where it is, the surest first.
    enum Origin: Int, Equatable, Sendable, Comparable {
        /// What viewers elsewhere timed for the episode: not this file.
        case crowd
        /// The server compared this file's sound with its season's.
        case sound
        /// The file's own chapters.
        case chapters

        static func < (one: Origin, other: Origin) -> Bool { one.rawValue < other.rawValue }

        /// For the log.
        var words: String {
            switch self {
            case .chapters: return "the file's own chapters"
            case .sound: return "the server, by comparing the sound of the season's episodes"
            case .crowd: return "the server, from what viewers elsewhere timed for the episode"
            }
        }
    }

    let kind: Kind
    let start: Double
    /// Where a skip lands.
    let end: Double
    let origin: Origin
    /// By sound: how many other episodes of the season begin it at the
    /// same place (`SkipTimes.Part.agreed`). Nothing for another origin.
    let agreed: Int

    /// For the log: "intro", "recap".
    var name: String { kind == .intro ? "intro" : "recap" }

    /// A part shorter than this is not worth a button, and one longer
    /// is not an intro or a recap, whoever says so.
    static let shortest = 5.0
    static let longest = 300.0
    /// The offer goes this long before the part ends: a press that late
    /// would only make the picture jump.
    static let margin = 2.0

    /// Whether going past it is offered at this place in the file.
    func isOffered(at position: Double) -> Bool {
        position >= start && position < end - Self.margin
    }

    /// The server's part as this file's, where it is a stretch that can
    /// be one: nil for anything else, which is then not there.
    init?(_ kind: Kind, _ part: SkipTimes.Part?) {
        guard let part, part.start >= 0, part.end - part.start >= Self.shortest, part.end - part.start <= Self.longest else { return nil }
        self.init(kind: kind, start: part.start, end: part.end, origin: part.by == .sound ? .sound : .crowd,
                  agreed: part.by == .sound ? part.agreed : 0)
    }

    init(kind: Kind, start: Double, end: Double, origin: Origin, agreed: Int = 0) {
        self.kind = kind
        self.start = start
        self.end = end
        self.origin = origin
        self.agreed = agreed
    }
}
