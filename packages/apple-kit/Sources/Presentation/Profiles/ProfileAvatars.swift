import Domain
import Phrasebook

/// One of the pictures a profile can have. The app draws it; a profile
/// keeps its `id`. Each suggests a name, so that a new profile can be
/// made without typing one.
public struct ProfileAvatar: Identifiable, Hashable, Sendable {
    public let id: String
    /// What a profile with this picture is called until somebody says
    /// otherwise.
    public let name: String
}

/// The pictures and the names a profile is offered. Somebody who wants
/// another name types it; nobody brings a picture of their own.
public enum ProfileAvatars {
    public static let all: [ProfileAvatar] = [
        ProfileAvatar(id: "fox", name: "Clever Fox"),
        ProfileAvatar(id: "panda", name: "Sleepy Panda"),
        ProfileAvatar(id: "owl", name: "Night Owl"),
        ProfileAvatar(id: "penguin", name: "Happy Penguin"),
        ProfileAvatar(id: "cat", name: "Cool Cat"),
        ProfileAvatar(id: "dog", name: "Top Dog"),
        ProfileAvatar(id: "lion", name: "Brave Lion"),
        ProfileAvatar(id: "frog", name: "Jumpy Frog"),
        ProfileAvatar(id: "unicorn", name: "Disco Unicorn"),
        ProfileAvatar(id: "octopus", name: "Captain Octopus"),
        ProfileAvatar(id: "koala", name: "Cuddly Koala"),
        ProfileAvatar(id: "tiger", name: "Tiny Tiger"),
        ProfileAvatar(id: "monkey", name: "Cheeky Monkey"),
        ProfileAvatar(id: "bear", name: "Sofa Bear"),
        ProfileAvatar(id: "rabbit", name: "Turbo Bunny"),
        ProfileAvatar(id: "dino", name: "Dino Boss"),
        ProfileAvatar(id: "robot", name: "Movie Robot"),
        ProfileAvatar(id: "alien", name: "Space Cadet"),
        ProfileAvatar(id: "rocket", name: "Rocket Rider"),
    ]

    /// Names that go with no picture in particular.
    public static let moreNames = ["Popcorn Chief", "Captain Couch", "Snack Master", "Blanket Burrito", "Remote Boss", "Pizza Wizard"]

    /// Every name on offer, the pictures' own first.
    public static var names: [String] { all.map(\.name) + moreNames }

    /// The pictures under the names a language gives them: "Clever
    /// Fox" is "Vulpea Isteață". The ids are the same in every
    /// language; a profile keeps the name it was given.
    public static func all(in profiles: any ProfilePhrases) -> [ProfileAvatar] {
        all.map { ProfileAvatar(id: $0.id, name: profiles.name(ofPicture: $0.id) ?? $0.name) }
    }

    /// Every name on offer in a language, the pictures' own first.
    public static func names(in profiles: any ProfilePhrases) -> [String] {
        all(in: profiles).map(\.name) + profiles.moreNames
    }

    public static func avatar(_ id: String?) -> ProfileAvatar? {
        id.flatMap { id in all.first { $0.id == id } }
    }

    /// How a picture is drawn, on every device: one character, set large
    /// on the profile's colour. Nil for a picture this build does not
    /// draw: the profile then has the first letter of its name.
    public static func drawing(of id: String?) -> String? {
        id.flatMap { drawn[$0] }
    }

    private static let drawn: [String: String] = [
        "fox": "🦊", "panda": "🐼", "owl": "🦉", "penguin": "🐧", "cat": "🐱", "dog": "🐶", "lion": "🦁",
        "frog": "🐸", "unicorn": "🦄", "octopus": "🐙", "koala": "🐨", "tiger": "🐯", "monkey": "🐵", "bear": "🐻",
        "rabbit": "🐰", "dino": "🦖", "robot": "🤖", "alien": "👽", "rocket": "🚀",
    ]
}

/// The colour a profile's picture stands on, by the profile's number
/// (`ProfilesModel.colours` of them), the same on every device: the
/// first is the brand's own violet, which each app draws from where it
/// has the brand; the others are these.
public enum ProfileColours {
    /// Red, green and blue, each from 0 to 1.
    public struct Tone: Equatable, Sendable {
        public let red: Double
        public let green: Double
        public let blue: Double
    }

    /// Nil: the brand's violet.
    public static func tone(_ colour: Int) -> Tone? {
        let count = others.count + 1
        let place = ((colour % count) + count) % count
        return place == 0 ? nil : others[place - 1]
    }

    private static let others = [
        Tone(red: 0.08, green: 0.65, blue: 0.62),
        Tone(red: 0.92, green: 0.58, blue: 0.13),
        Tone(red: 0.88, green: 0.27, blue: 0.45),
        Tone(red: 0.20, green: 0.56, blue: 0.93),
        Tone(red: 0.36, green: 0.70, blue: 0.30),
    ]
}
