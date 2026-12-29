import Domain
import Foundation

/// A watch history, a list and how its page was left, the titles
/// waited for, a set of track
/// choices, a language and a look of the subtitles and whether intros
/// are gone past by themselves per profile, in the app's preferences,
/// on this Apple TV only.
///
/// The first profile (`Profile.everyone`) owns what the app kept before
/// there were profiles, under the keys it was written with: nothing is
/// moved, and a household that never adds a profile sees no change.
/// Every other profile's keys carry its id.
public final class DefaultsProfileMemory: ProfileMemory, @unchecked Sendable {
    private let defaults: UserDefaults
    private let lock = NSLock()
    /// One of each per profile for as long as the app runs: each keeps
    /// what it read, so two over the same keys would drift apart.
    private var histories: [String: DefaultsWatchHistory] = [:]
    private var choices: [String: DefaultsTrackChoices] = [:]
    private var sharings: [String: ProfileSharingKeep] = [:]
    private let keychainService: String?
    /// Where it is noted which id leads to which keys, for a profile
    /// that was adopted under another id (`adopt`): the empty word is
    /// the first profile's keys.
    static let scopesKey = "profileScopes"

    /// `keychainService`: the app's bundle id, under which each
    /// profile's account with the service its history is shared with is
    /// kept in the Keychain; without one (the package's tests) an
    /// account lives as long as this object.
    public init(defaults: UserDefaults = .standard, keychainService: String? = nil) {
        self.defaults = defaults
        self.keychainService = keychainService
    }

    public func history(of profile: Profile) -> any WatchHistory {
        opened(for: profile).history
    }

    public func trackChoices(of profile: Profile) -> any TrackChoices {
        opened(for: profile).choices
    }

    public func myList(of profile: Profile) -> any MyList {
        DefaultsMyList(defaults: defaults, scope: scope(of: profile))
    }

    public func waitList(of profile: Profile) -> any WaitList {
        DefaultsWaitList(defaults: defaults, scope: scope(of: profile))
    }

    public func listArrangement(of profile: Profile) -> any ListArrangementStore {
        DefaultsListArrangement(defaults: defaults, scope: scope(of: profile))
    }

    public func subtitleLook(of profile: Profile) -> any SubtitleLookStore {
        DefaultsSubtitleLook(defaults: defaults, scope: scope(of: profile))
    }

    public func subtitleLanguage(of profile: Profile) -> any SubtitleLanguageStore {
        DefaultsSubtitleLanguage(defaults: defaults, scope: scope(of: profile))
    }

    public func introSkipping(of profile: Profile) -> any IntroSkippingStore {
        DefaultsIntroSkipping(defaults: defaults, scope: scope(of: profile))
    }

    public func sharing(of profile: Profile) -> any SharingKeep {
        lock.withLock {
            let keep = sharings[profile.id] ?? ProfileSharingKeep(defaults: defaults, scope: scope(of: profile), service: keychainService)
            sharings[profile.id] = keep
            return keep
        }
    }

    public func standingTelling(of profile: Profile) -> any StandingTellingStore {
        DefaultsStandingTelling(defaults: defaults, scope: scope(of: profile))
    }

    public func listTelling(of profile: Profile) -> any ListTellingStore {
        DefaultsListTelling(defaults: defaults, scope: scope(of: profile))
    }

    public func choiceTelling(of profile: Profile) -> any ChoiceTellingStore {
        DefaultsChoiceTelling(defaults: defaults, scope: scope(of: profile))
    }

    public func forget(_ profile: Profile) {
        let kept = opened(for: profile)
        kept.history.forgetAll()
        kept.choices.forgetAll()
        myList(of: profile).forgetAll()
        waitList(of: profile).forgetAll()
        listArrangement(of: profile).forget()
        subtitleLook(of: profile).forget()
        subtitleLanguage(of: profile).forget()
        introSkipping(of: profile).forget()
        sharing(of: profile).forget()
        standingTelling(of: profile).forget()
        listTelling(of: profile).forget()
        choiceTelling(of: profile).forget()
        lock.withLock {
            histories[profile.id] = nil
            choices[profile.id] = nil
            sharings[profile.id] = nil
            if var scopes = defaults.dictionary(forKey: Self.scopesKey) as? [String: String], scopes.removeValue(forKey: profile.id) != nil {
                defaults.set(scopes, forKey: Self.scopesKey)
            }
        }
    }

    /// Under which keys a profile's things are kept: its id's, the keys
    /// the app wrote before there were profiles for the first one, or
    /// those of the profile it was adopted for.
    private func scope(of profile: Profile) -> String? {
        if let kept = (defaults.dictionary(forKey: Self.scopesKey) as? [String: String])?[profile.id] { return kept.isEmpty ? nil : kept }
        return profile.id == Profile.everyone.id ? nil : profile.id
    }

    /// A profile that a server knows by another id keeps what was
    /// remembered for it: nothing is moved, the other id is noted as
    /// leading to the same keys.
    public func adopt(_ id: String, for profile: Profile) {
        guard id != profile.id else { return }
        lock.withLock {
            var scopes = (defaults.dictionary(forKey: Self.scopesKey) as? [String: String]) ?? [:]
            scopes[id] = scope(of: profile) ?? ""
            scopes[profile.id] = nil
            defaults.set(scopes, forKey: Self.scopesKey)
            histories[id] = histories.removeValue(forKey: profile.id)
            choices[id] = choices.removeValue(forKey: profile.id)
            sharings[id] = sharings.removeValue(forKey: profile.id)
        }
    }

    private func opened(for profile: Profile) -> (history: DefaultsWatchHistory, choices: DefaultsTrackChoices) {
        lock.withLock {
            let scope = scope(of: profile)
            let history = histories[profile.id] ?? DefaultsWatchHistory(defaults: defaults, scope: scope)
            let chosen = choices[profile.id] ?? DefaultsTrackChoices(defaults: defaults, scope: scope)
            histories[profile.id] = history
            choices[profile.id] = chosen
            return (history, chosen)
        }
    }
}
