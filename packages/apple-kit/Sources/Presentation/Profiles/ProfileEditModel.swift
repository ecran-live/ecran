import Domain
import Observation
import Phrasebook

/// The page where a profile gets its picture and its name: a new one,
/// or one that is changed.
///
/// Nobody has to type. A new profile opens with a picture and that
/// picture's name already given, so one press makes it. Another picture
/// brings its own name along, until somebody has chosen a name from the
/// list or typed one: then the name is theirs and stays.
@MainActor
@Observable
public final class ProfileEditModel {
    public enum Purpose: Hashable, Sendable {
        case adding
        case editing(Profile)
    }

    public let purpose: Purpose
    /// The pictures, each with the name it comes with in the app's
    /// language.
    public let avatars: [ProfileAvatar]
    private let phrases: Phrasebook
    /// Nil: the first letter of the name.
    public private(set) var picture: String?
    public private(set) var name: String
    /// Why the name will not do, as the page says it.
    public private(set) var refusal: String?

    private let profiles: ProfilesModel
    /// Somebody chose or typed the name: a picture no longer changes it.
    private var nameIsTheirs: Bool

    public init(purpose: Purpose, profiles: ProfilesModel, phrases: Phrasebook = .english) {
        self.purpose = purpose
        self.profiles = profiles
        self.phrases = phrases
        avatars = ProfileAvatars.all(in: phrases.profiles)
        switch purpose {
        case .adding:
            let proposal = profiles.proposal()
            picture = proposal.picture
            name = proposal.name
            nameIsTheirs = false
        case .editing(let profile):
            picture = ProfileAvatars.avatar(profile.picture)?.id
            name = profile.name
            nameIsTheirs = true
        }
    }

    // MARK: what the page shows

    public var heading: String {
        switch purpose {
        case .adding: return phrases.profiles.newProfile
        case .editing(let profile): return phrases.profiles.edit(profile.name)
        }
    }

    /// The names to choose from: those nobody else has.
    public var names: [String] {
        profiles.names(besides: edited)
    }

    /// Which of the app's colours the picture has: the profile's own,
    /// and for a new one the colour it will be given.
    public var colour: Int {
        if let edited { return edited.colour }
        let used = Set(profiles.profiles.map(\.colour))
        return (0..<ProfilesModel.colours).first { !used.contains($0) } ?? profiles.profiles.count % ProfilesModel.colours
    }

    public var canSave: Bool {
        !name.allSatisfy(\.isWhitespace)
    }

    // MARK: what the remote does

    /// `id`: one of `avatars`; nil: the letter.
    public func choose(picture id: String?) {
        picture = ProfileAvatars.avatar(id)?.id
        guard !nameIsTheirs, let suggested = avatars.first(where: { $0.id == id })?.name, names.contains(suggested) else { return }
        name = suggested
        refusal = nil
    }

    /// A name from the list.
    public func choose(name: String) {
        self.name = name
        nameIsTheirs = true
        refusal = nil
    }

    /// A name typed on the keyboard. Emptied, the name is nobody's
    /// again, and the next picture names the profile.
    public func type(name: String) {
        guard name != self.name else { return }
        self.name = name
        nameIsTheirs = !name.allSatisfy(\.isWhitespace)
        refusal = nil
    }

    /// The profile as it was added or changed; nil when the name will
    /// not do, and `refusal` says why.
    public func save() -> Profile? {
        let change: ProfilesModel.Change
        switch purpose {
        case .adding: change = profiles.add(named: name, picture: picture)
        case .editing(let profile): change = profiles.change(profile, name: name, picture: picture)
        }
        switch change {
        case .done(let profile):
            refusal = nil
            return profile
        case .refused(let why):
            refusal = why
            return nil
        }
    }

    private var edited: Profile? {
        if case .editing(let profile) = purpose { return profile }
        return nil
    }
}
