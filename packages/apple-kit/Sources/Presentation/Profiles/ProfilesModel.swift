import Domain
import Foundation
import Observation
import Phrasebook

/// Who watches on this Apple TV, and who is watching now.
///
/// There is always at least one profile. With one, there is nobody to
/// tell apart: it is the household's. With more, the app goes on at
/// every start as whoever watched last, and somebody else says so
/// on the profiles' page. Who is
/// watching decides which history, which list and which choices of
/// sound and subtitles the screens see.
///
/// **Where the server keeps profiles, these are a copy of the server's**
/// (`look(at:)`): drawn at once from what this device kept, and brought
/// together with the server's each time it is asked. A change made here
/// is so at once and told behind it; one the server could not be told is
/// told at the next look. Who is watching stays each device's own.
@MainActor
@Observable
public final class ProfilesModel {
    public private(set) var profiles: [Profile]
    public private(set) var current: Profile
    /// This device is a guest's, and whoever uses it was not told yet
    /// what the server keeps of a guest: a page says so, once
    /// (`guestWasTold`).
    public private(set) var tellsAGuest = false
    /// This device is a guest's, as far as a server was asked: what is
    /// the owner's alone (the way to the server's own pages) is not
    /// offered on it. As it was last known until the server is asked.
    public private(set) var isAGuests = false

    private let store: any ProfileStore
    private let memory: any ProfileMemory
    /// What is kept of telling a server; nil where nothing is told to one.
    private let telling: (any ProfileTellingStore)?
    private var told: ProfileTelling
    /// The server's profiles, as the last look was given them.
    private var server: (any ProfileKeeping)?
    private var looking: Task<Void, Never>?
    /// The look a change made here asked for, until it has begun.
    private var asked: Task<Void, Never>?
    /// A change was made here, or a look asked for, while one ran.
    private var again = false
    /// How many changes were made here: a look that began before one
    /// takes nothing from the server over it.
    private var changes = 0
    private let log: any EventLog
    private let newID: @MainActor () -> String
    /// Asked each time something is said: this model outlives a change
    /// of the language.
    private let phrases: Phrases

    /// How many an Apple TV holds: a row of cards that fits the screen.
    public static let most = 6
    public static let longestName = Profile.longestName
    /// How many colours a profile's picture may have.
    public static let colours = 6

    public init(store: any ProfileStore, memory: any ProfileMemory, telling: (any ProfileTellingStore)? = nil, log: any EventLog,
                newID: @escaping @MainActor () -> String = { UUID().uuidString },
                phrases: @escaping Phrases = { .english }) {
        self.phrases = phrases
        self.store = store
        self.memory = memory
        self.telling = telling
        let kept = telling?.load() ?? ProfileTelling()
        told = kept
        isAGuests = kept.isAGuests
        self.log = log
        self.newID = newID
        let roster = store.load() ?? .initial
        profiles = roster.profiles
        current = roster.profiles.first { $0.id == roster.currentID } ?? roster.profiles[0]
        log.note(roster.profiles.count == 1 ? "profiles: one, \(current.name)"
            : "profiles: \(roster.profiles.count), going on as \(current.name), who watched last")
    }

    // MARK: what the screens ask

    public var canAdd: Bool { profiles.count < Self.most }

    /// Whose things a page shows, where it has to say so: nil while the
    /// Apple TV has one profile, and there is nobody to tell apart.
    public var viewer: Profile? { profiles.count > 1 ? current : nil }
    public var viewerName: String? { viewer?.name }

    /// The current one's history, list and choices of sound and subtitles.
    public var history: any WatchHistory { memory.history(of: current) }
    public var myList: any MyList { memory.myList(of: current) }
    public var waitList: any WaitList { memory.waitList(of: current) }
    public var listArrangement: any ListArrangementStore { memory.listArrangement(of: current) }
    public var trackChoices: any TrackChoices { memory.trackChoices(of: current) }
    public var subtitleLook: any SubtitleLookStore { memory.subtitleLook(of: current) }
    public var subtitleLanguage: any SubtitleLanguageStore { memory.subtitleLanguage(of: current) }
    public var introSkipping: any IntroSkippingStore { memory.introSkipping(of: current) }
    /// What whoever is watching keeps of the history they share with a service.
    public var sharing: any SharingKeep { memory.sharing(of: current) }
    /// What is kept of telling a server where their films and episodes stand.
    public var standingTelling: any StandingTellingStore { memory.standingTelling(of: current) }
    /// What is kept of telling a server their list, and what they chose.
    public var listTelling: any ListTellingStore { memory.listTelling(of: current) }
    public var choiceTelling: any ChoiceTellingStore { memory.choiceTelling(of: current) }

    // MARK: who is watching

    public func choose(_ profile: Profile) {
        guard let found = profiles.first(where: { $0.id == profile.id }), found != current else { return }
        current = found
        keep()
        log.note("profiles: \(found.name) is watching")
    }

    /// For a launch driven without a remote. False when nobody has that name.
    @discardableResult
    public func choose(named name: String) -> Bool {
        guard let found = profiles.first(where: { Self.same($0.name, name) }) else { return false }
        choose(found)
        return true
    }

    // MARK: the profiles themselves

    public enum Change: Equatable, Sendable {
        case done(Profile)
        /// Why not, as the screen says it.
        case refused(String)
    }

    /// A new profile, with nothing remembered. Who is watching does not
    /// change: the new card is there to be chosen. `picture`: one of
    /// `ProfileAvatars`, or nil for the first letter of the name.
    @discardableResult
    public func add(named name: String, picture: String? = nil) -> Change {
        guard canAdd else { return .refused(phrases().profiles.holdsAtMost(Self.most)) }
        switch cleaned(name, besides: nil) {
        case .failure(let refusal):
            return .refused(refusal.sentence)
        case .success(let name):
            let used = Set(profiles.map(\.colour))
            let colour = (0..<Self.colours).first { !used.contains($0) } ?? profiles.count % Self.colours
            let profile = Profile(id: newID(), name: name, colour: colour, picture: ProfileAvatars.avatar(picture)?.id)
            profiles.append(profile)
            keep()
            changed(kept: profile.id)
            log.note("profiles: \(name) was added\(profile.picture.map { " with the \($0)" } ?? ""), \(profiles.count) now")
            return .done(profile)
        }
    }

    @discardableResult
    public func rename(_ profile: Profile, to name: String) -> Change {
        change(profile, name: name, picture: profiles.first { $0.id == profile.id }?.picture)
    }

    /// Another name, another picture, or both. What is remembered for
    /// the profile stays with it.
    @discardableResult
    public func change(_ profile: Profile, name: String, picture: String?) -> Change {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return .refused(phrases().profiles.profileIsGone) }
        switch cleaned(name, besides: profile) {
        case .failure(let refusal):
            return .refused(refusal.sentence)
        case .success(let name):
            let before = profiles[index]
            profiles[index].name = name
            profiles[index].picture = ProfileAvatars.avatar(picture)?.id
            let after = profiles[index]
            guard after != before else { return .done(after) }
            if current.id == profile.id { current = after }
            keep()
            changed(kept: profile.id)
            if before.name != name { log.note("profiles: \(before.name) is now called \(name)") }
            if before.picture != after.picture {
                log.note("profiles: \(name) has \(after.picture.map { "the \($0)" } ?? "a letter") for a picture")
            }
            return .done(after)
        }
    }

    // MARK: what a new profile is offered

    /// A picture and a name for a profile nobody has described yet: the
    /// first picture no profile has, with its name; and a name alone
    /// once the pictures are all taken (the same picture twice is fine).
    public func proposal() -> (picture: String?, name: String) {
        let taken = Set(profiles.compactMap(\.picture))
        let free = names(besides: nil)
        if let avatar = ProfileAvatars.all(in: phrases().profiles).first(where: { !taken.contains($0.id) && free.contains($0.name) }) {
            return (avatar.id, avatar.name)
        }
        return (ProfileAvatars.all.first { !taken.contains($0.id) }?.id, free.first ?? "")
    }

    /// The names on offer that nobody else has. `profile`: whose name
    /// is being chosen; its own stays on offer.
    public func names(besides profile: Profile?) -> [String] {
        ProfileAvatars.names(in: phrases().profiles).filter { name in !profiles.contains { $0.id != profile?.id && Self.same($0.name, name) } }
    }

    /// The last profile stays: there is always somebody.
    public func canRemove(_ profile: Profile) -> Bool {
        profiles.count > 1 && profiles.contains { $0.id == profile.id }
    }

    /// The profile goes, with everything this Apple TV remembers for it.
    /// If it was the one watching, the first of the others is.
    public func remove(_ profile: Profile) {
        guard canRemove(profile) else { return }
        profiles.removeAll { $0.id == profile.id }
        memory.forget(profile)
        if current.id == profile.id { current = profiles[0] }
        keep()
        changed(removed: profile.id)
        log.note("profiles: \(profile.name) was removed with what was remembered for it, \(profiles.count) left")
    }

    // MARK: the server's profiles

    /// Brings this device's profiles and the server's together, where the
    /// server keeps any (`people`; nil: this device has its own, as it
    /// had before).
    ///
    /// - What was removed here and not told yet is taken out there.
    /// - **Meeting a server for the first time, and one that has nobody,
    ///   this device says its own.** One with an id the server has is
    ///   that profile, as the server has it; one whose name the server
    ///   has is that person too, and what was remembered here stays with
    ///   it; any other is made there.
    /// - **After that the server's are what is so**: what was changed
    ///   here and not told yet is said, and a profile the server no
    ///   longer has was removed on another device, or forgotten by the
    ///   server's owner, and goes here with what was remembered for it.
    /// - One the server has no room for stays on this device, and is said
    ///   again at every look.
    ///
    /// Nothing is taken from a server that could not be asked, and
    /// nothing over a change made here while it was.
    public func look(at people: (any ProfileKeeping)?) async {
        server = people
        guard people != nil, telling != nil else { return }
        if let looking {
            again = true
            await looking.value
            return
        }
        let task = Task { @MainActor [weak self] in
            var passes = 0
            repeat {
                self?.again = false
                await self?.bringTogether()
                passes += 1
            } while self?.again == true && passes < 4
            self?.looking = nil
        }
        looking = task
        await task.value
    }

    /// Whoever uses this device read what the server keeps of a guest.
    public func guestWasTold() {
        tellsAGuest = false
        guard told.isAGuests, !told.guestWasTold else { return }
        told.guestWasTold = true
        telling?.save(told)
    }

    /// Everything that was to be told has been, or was given up on until
    /// the next look. For a test.
    public func settled() async {
        while true {
            if let asked {
                self.asked = nil
                await asked.value
            } else if let looking {
                await looking.value
            } else {
                return
            }
        }
    }

    private func changed(kept id: String? = nil, removed: String? = nil) {
        guard let telling else { return }
        changes += 1
        if let id { told.untoldKept.insert(id) }
        if let removed {
            told.untoldKept.remove(removed)
            told.untoldRemoved.insert(removed)
        }
        telling.save(told)
        guard let server else { return }
        asked = Task { await look(at: server) }
    }

    private func bringTogether() async {
        guard let people = server, let telling else { return }
        let began = changes
        // To a server that was never told, nothing of this device's is
        // to be taken back.
        let first = told.sentTo != people.server
        if first { told.untoldRemoved = [] }
        do {
            for id in told.untoldRemoved.sorted() {
                try await people.remove(id)
                told.untoldRemoved.remove(id)
                telling.save(told)
            }
            var theirs = try await people.profiles()
            let fresh = first || theirs.isEmpty
            var joined: [String: String] = [:]
            var staying = Set<String>()
            for id in profiles.map(\.id) where fresh || told.untoldKept.contains(id) {
                guard let local = profiles.first(where: { $0.id == id }) else { continue }
                if let at = theirs.firstIndex(where: { $0.id == id }) {
                    // Met for the first time, the server's stands; changed
                    // here since, it is said anew.
                    guard !fresh, theirs[at] != local else { continue }
                    do {
                        try await said(local, to: people)
                        theirs[at] = local
                    } catch ProfileRefusal.taken {
                        log.note("profiles: the server has another called \(local.name): \(theirs[at].name) keeps its name")
                    }
                } else if let named = theirs.first(where: { Self.same($0.name, local.name) }) {
                    joined[id] = named.id
                } else if !Profile.isAName(local.name) || !Profile.isAnID(local.id) || !(local.picture.map(Profile.isAPicture) ?? true) {
                    // What a server takes no profile for stays here.
                    staying.insert(id)
                } else {
                    do {
                        try await said(local, to: people)
                        theirs.append(local)
                    } catch ProfileRefusal.full {
                        staying.insert(id)
                        log.note("profiles: the server has as many as it keeps: \(local.name) stays on this device alone")
                    } catch ProfileRefusal.taken {
                        theirs = try await people.profiles()
                        if let named = theirs.first(where: { Self.same($0.name, local.name) }) { joined[id] = named.id } else { staying.insert(id) }
                    }
                }
            }
            guard changes == began else {
                again = true
                return
            }
            take(theirs, joined: joined, staying: staying)
            told.sentTo = people.server
            told.untoldKept = staying
            told.untoldRemoved = []
            telling.save(told)
            // Whose this device is does not change: a server is asked once.
            if told.standingOf != people.server, let guests = try? await people.ofAGuest() {
                told.standingOf = people.server
                told.isAGuests = guests
                told.guestWasTold = false
                telling.save(told)
            }
            tellsAGuest = told.standingOf == people.server && told.isAGuests && !told.guestWasTold
            isAGuests = told.standingOf == people.server && told.isAGuests
        } catch {
            telling.save(told)
            log.note("profiles: the server was not asked who watches: \((error as? Failure)?.message ?? "\(error)")")
        }
    }

    /// A profile said to the server, and noted as told once it is.
    private func said(_ profile: Profile, to people: any ProfileKeeping) async throws {
        try await people.keep(profile)
        told.untoldKept.remove(profile.id)
        telling?.save(told)
    }

    /// The server's profiles become this device's.
    private func take(_ theirs: [Profile], joined: [String: String], staying: Set<String>) {
        let before = profiles
        let kept = Set(theirs.map(\.id))
        for profile in before {
            if let servers = joined[profile.id] {
                memory.adopt(servers, for: profile)
                log.note("profiles: \(profile.name) is the one the server has by that name: what was remembered here stays with it")
            } else if !kept.contains(profile.id), !staying.contains(profile.id) {
                memory.forget(profile)
                log.note("profiles: \(profile.name) is on the server no longer: it went here with what was remembered for it")
            }
        }
        let next = theirs + before.filter { staying.contains($0.id) }
        guard !next.isEmpty else { return }
        let watching = joined[current.id] ?? current.id
        let now = next.first { $0.id == watching } ?? next[0]
        guard next != before || now != current else { return }
        profiles = next
        current = now
        keep()
        log.note("profiles: \(next.count) as the server has them, \(now.name) is watching")
    }

    // MARK: small things

    private func keep() {
        store.save(ProfileRoster(profiles: profiles, currentID: current.id))
    }

    private struct Refusal: Error {
        let sentence: String
    }

    /// The name as it is kept: what is drawn of it, trimmed, with single
    /// spaces.
    private func cleaned(_ name: String, besides profile: Profile?) -> Result<String, Refusal> {
        let name = Profile.name(from: name)
        guard !name.isEmpty else { return .failure(Refusal(sentence: phrases().profiles.needsAName)) }
        guard name.count <= Self.longestName, name.unicodeScalars.count <= Profile.longestNameToAServer else {
            return .failure(Refusal(sentence: phrases().profiles.nameAtMost(Self.longestName)))
        }
        if let taken = profiles.first(where: { $0.id != profile?.id && Self.same($0.name, name) }) {
            return .failure(Refusal(sentence: phrases().profiles.alreadyCalled(taken.name)))
        }
        return .success(name)
    }

    private static func same(_ a: String, _ b: String) -> Bool {
        a.compare(b.trimmingCharacters(in: .whitespacesAndNewlines), options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }
}
