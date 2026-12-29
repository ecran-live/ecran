import Foundation

/// What the app this one replaces left for it: an app by the same
/// maker, under another identifier, on the same Apple TV. tvOS keeps
/// each app's preferences to itself, so the app before has to leave a
/// copy where both can reach; what it keeps in the Keychain can be
/// read where it is.
public struct Handover: Sendable, Equatable {
    /// Its preferences, whole: a property list of names and values.
    public let preferences: Data
    /// Its credentials, by the name each is kept under.
    public let secrets: [String: Data]

    public init(preferences: Data, secrets: [String: Data]) {
        self.preferences = preferences
        self.secrets = secrets
    }
}

/// How much of a handover was taken in.
public struct HandoverCount: Sendable, Equatable {
    public let preferences: Int
    public let secrets: Int

    public init(preferences: Int, secrets: Int) {
        self.preferences = preferences
        self.secrets = secrets
    }
}

/// The app this one replaces, as far as this one reaches it.
public protocol HandoverSource: Sendable {
    /// What it left, or nil where it left nothing.
    func left() -> Handover?
    /// Removes the copy it left, and leaves word that it was taken, so
    /// that it leaves no other. What it keeps for itself is not touched:
    /// it goes on working.
    func remove()
}

/// This app's own keeping, as a handover goes into it.
public protocol HandoverKeep: Sendable {
    /// A handover was taken in before.
    var taken: Bool { get }
    /// This app has kept no preference yet.
    var holdsNothing: Bool { get }
    /// Makes every preference this app's own, and every credential it
    /// has none of under the same name, and remembers that it did. Nil,
    /// and nothing kept, where the preferences cannot be read.
    func take(_ handover: Handover) -> HandoverCount?
}
