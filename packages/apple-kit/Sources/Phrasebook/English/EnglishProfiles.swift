struct EnglishProfiles: ProfilePhrases {
    let device: EnglishDevice

    let whosWatching = "Who's watching?"
    let watchingNow = "Watching now"
    let addProfile = "Add profile"
    let changePictureOrName = "Change picture or name"
    let everybodySharesOne = "Everybody shares one profile now. Add one, and each has a Continue watching row, a list and subtitle choices of their own."
    var holdToChange: String {
        switch device.kind {
        case .mac: return "The menu behind the name changes the picture or name of whoever is watching, or removes the profile."
        case .iPhone, .iPad: return "The menu behind the picture of whoever is watching changes their picture or name, or removes the profile."
        case .appleTV: return "Hold a profile to change its picture or name, or to remove it."
        }
    }

    func removeQuestion(_ name: String) -> String { "Remove \(name)?" }
    var whatGoesWithIt: String { "What \(device.this) remembers for this profile goes with it: what was watched, where each play stopped, its list, and the sound and subtitles chosen." }
    func profile(_ name: String, watchingNow: Bool) -> String {
        watchingNow ? "Profile \(name), watching now" : "Profile \(name)"
    }

    let newProfile = "New profile"
    func edit(_ name: String) -> String { "Edit \(name)" }
    let picture = "Picture"
    let name = "Name"
    let orTypeAName = "Or type a name"
    let save = "Save"
    var menuGoesBackWithoutSaving: String { "\(device.back) goes back without saving." }
    func name(_ name: String, chosen: Bool) -> String { chosen ? "Name: \(name), chosen" : "Name: \(name)" }
    func picture(_ id: String?, chosen: Bool) -> String {
        let picture = "Picture: \(id ?? "letter")"
        return chosen ? "\(picture), chosen" : picture
    }

    let whatThisServerKeeps = "What this server keeps"
    let keepsOfAGuest = "This server keeps the names of the profiles made on your devices, and for each what it watched, where it stopped, a list of what was played, when and on which of your devices, what is on its list, and the sound and the subtitles it chose. Its owner's pages show the names and how many titles and plays, never which. The server's own files hold them unencrypted."
    let understood = "OK"

    func holdsAtMost(_ profiles: Int) -> String { "\(device.thisFirst) holds \(profiles) profiles at most." }
    let profileIsGone = "That profile is gone."
    let needsAName = "A profile needs a name."
    func nameAtMost(_ letters: Int) -> String { "A name can be \(letters) letters long at most." }
    func alreadyCalled(_ name: String) -> String { "There is already a profile called \(name)." }

    func name(ofPicture id: String) -> String? { Self.names[id] }
    let moreNames = ["Popcorn Chief", "Captain Couch", "Snack Master", "Blanket Burrito", "Remote Boss", "Pizza Wizard"]

    private static let names = [
        "fox": "Clever Fox", "panda": "Sleepy Panda", "owl": "Night Owl", "penguin": "Happy Penguin", "cat": "Cool Cat",
        "dog": "Top Dog", "lion": "Brave Lion", "frog": "Jumpy Frog", "unicorn": "Disco Unicorn",
        "octopus": "Captain Octopus", "koala": "Cuddly Koala", "tiger": "Tiny Tiger", "monkey": "Cheeky Monkey",
        "bear": "Sofa Bear", "rabbit": "Turbo Bunny", "dino": "Dino Boss", "robot": "Movie Robot", "alien": "Space Cadet",
        "rocket": "Rocket Rider",
    ]
}
