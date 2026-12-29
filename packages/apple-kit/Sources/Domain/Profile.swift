import Foundation

/// Somebody who watches. Each profile has a history of its own (what to
/// go on watching, where each play stopped, what was watched) and its own
/// choices of sound and subtitles, on this device. A server that keeps
/// profiles (`ProfileKeeping`) is told who they are, so that every device
/// of the same home has the same ones: its id, its name, its colour and
/// its picture's name, and nothing of what is remembered for it.
public struct Profile: Identifiable, Hashable, Sendable {
    public let id: String
    public var name: String
    /// Which of the app's colours its picture has, from 0.
    public var colour: Int
    /// Which of the app's pictures it has, by that picture's name; nil,
    /// or a name this build does not know: the first letter of its name.
    public var picture: String?

    public init(id: String, name: String, colour: Int, picture: String? = nil) {
        self.id = id
        self.name = name
        self.colour = colour
        self.picture = picture
    }

    /// The profile every Apple TV starts with: it holds what the app
    /// remembered before there were profiles, and is the whole household's
    /// until somebody adds another.
    public static let everyone = Profile(id: "everyone", name: "Everyone", colour: 0)
}

public extension Profile {
    /// The most a name has, as a person counts its characters, and as a
    /// server counts them: a letter with its marks, or a picture made of
    /// several parts, is one to a person and several to a server.
    static let longestName = 20
    static let longestNameToAServer = 40

    /// A name as it is kept, from what was typed: what is drawn of it,
    /// with single spaces and none at either end. What is not drawn (a
    /// character that only directs how others are set) is left out, but
    /// for the one that joins the parts of a picture: a server takes a
    /// name with nothing else in it.
    static func name(from typed: String) -> String {
        let drawn = String(String.UnicodeScalarView(typed.unicodeScalars.filter { scalar in
            if scalar == "\u{200D}" || scalar.properties.isWhitespace { return true }
            switch scalar.properties.generalCategory {
            case .control, .format, .surrogate, .privateUse, .unassigned, .lineSeparator, .paragraphSeparator: return false
            default: return true
            }
        }))
        return drawn.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Whether a name is one a profile may have: one that `name(from:)`
    /// leaves as it is, within both lengths.
    static func isAName(_ name: String) -> Bool {
        !name.isEmpty && name == Profile.name(from: name) && name.count <= longestName && name.unicodeScalars.count <= longestNameToAServer
    }

    /// Whether an id is one a server takes: a few letters, digits, dashes
    /// and underscores.
    static func isAnID(_ id: String) -> Bool {
        (1...36).contains(id.utf8.count) && id.utf8.allSatisfy { byte in
            (0x30...0x39).contains(byte) || (0x41...0x5A).contains(byte) || (0x61...0x7A).contains(byte) || byte == 0x2D || byte == 0x5F
        }
    }

    /// Whether a picture's name is one a server takes.
    static func isAPicture(_ name: String) -> Bool {
        guard let first = name.utf8.first, (0x61...0x7A).contains(first), name.utf8.count <= 32 else { return false }
        return name.utf8.allSatisfy { (0x61...0x7A).contains($0) || (0x30...0x39).contains($0) || $0 == 0x2D }
    }
}

/// The profiles of this Apple TV, in the order they were made, and the
/// one that watched last.
public struct ProfileRoster: Equatable, Sendable {
    /// Never empty.
    public var profiles: [Profile]
    public var currentID: String

    public init(profiles: [Profile], currentID: String) {
        self.profiles = profiles
        self.currentID = currentID
    }

    /// Before anybody added one.
    public static let initial = ProfileRoster(profiles: [.everyone], currentID: Profile.everyone.id)
}
