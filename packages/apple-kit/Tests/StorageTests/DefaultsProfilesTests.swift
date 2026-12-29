import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsProfilesTests {
    private let ana = Profile(id: "3F2A", name: "Ana", colour: 1)
    private let film = Playable.film(titleID: "tt0083658")

    /// Preferences of the test's own, removed afterwards.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let suite = "profiles-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    private func entry(at position: Double) -> WatchEntry {
        WatchEntry(playable: film, title: Title(id: "tt0083658", kind: .film, name: "Blade Runner"), position: position,
                   duration: 7000, at: Date(timeIntervalSince1970: 100))
    }

    // MARK: who watches

    @Test func nothingKeptIsNoRosterAndARosterComesBackAsItWas() {
        withDefaults { defaults in
            #expect(DefaultsProfileStore(defaults: defaults).load() == nil)
            let roster = ProfileRoster(profiles: [.everyone, ana], currentID: ana.id)
            DefaultsProfileStore(defaults: defaults).save(roster)
            #expect(DefaultsProfileStore(defaults: defaults).load() == roster)
        }
    }

    @Test func somethingElseUnderTheKeyIsReadAsNothingKept() {
        withDefaults { defaults in
            defaults.set("not profiles", forKey: DefaultsProfileStore.key)
            #expect(DefaultsProfileStore(defaults: defaults).load() == nil)
            defaults.set(Data(#"{"profiles":[],"current":"x"}"#.utf8), forKey: DefaultsProfileStore.key)
            #expect(DefaultsProfileStore(defaults: defaults).load() == nil)
        }
    }

    @Test func aPictureIsKeptAndWhatWasKeptBeforePicturesStillReads() {
        withDefaults { defaults in
            let owl = Profile(id: "0WL", name: "Night Owl", colour: 2, picture: "owl")
            DefaultsProfileStore(defaults: defaults).save(ProfileRoster(profiles: [.everyone, owl], currentID: owl.id))
            #expect(DefaultsProfileStore(defaults: defaults).load()?.profiles.last == owl)
            // As an earlier version wrote it: no picture at all.
            defaults.set(Data(#"{"profiles":[{"id":"everyone","name":"Everyone","colour":0},{"id":"3F2A","name":"Ana","colour":1}],"current":"3F2A"}"#.utf8),
                         forKey: DefaultsProfileStore.key)
            #expect(DefaultsProfileStore(defaults: defaults).load() == ProfileRoster(profiles: [.everyone, ana], currentID: ana.id))
        }
    }

    // MARK: what each remembers

    @Test func theFirstProfileOwnsWhatWasKeptBeforeThereWereProfiles() {
        withDefaults { defaults in
            DefaultsWatchHistory(defaults: defaults).record(entry(at: 600))
            DefaultsTrackChoices(defaults: defaults).keep(TrackChoice(subtitles: .off), for: "tt0083658")
            let memory = DefaultsProfileMemory(defaults: defaults)
            #expect(memory.history(of: .everyone).entry(of: film)?.position == 600)
            #expect(memory.trackChoices(of: .everyone).choice(for: "tt0083658") == TrackChoice(subtitles: .off))
            #expect(memory.history(of: ana).entries().isEmpty)
            #expect(memory.trackChoices(of: ana).choice(for: "tt0083658") == nil)
        }
    }

    @Test func eachProfileKeepsItsOwnAcrossLaunches() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            memory.history(of: ana).record(entry(at: 1200))
            memory.history(of: .everyone).record(entry(at: 300))
            memory.trackChoices(of: ana).keep(TrackChoice(audio: TrackWish(language: "ro")), for: "tt0083658")
            let later = DefaultsProfileMemory(defaults: defaults)
            #expect(later.history(of: ana).entry(of: film)?.position == 1200)
            #expect(later.history(of: .everyone).entry(of: film)?.position == 300)
            #expect(later.trackChoices(of: ana).choice(for: "tt0083658")?.audio?.language == "ro")
            #expect(later.trackChoices(of: .everyone).choice(for: "tt0083658") == nil)
        }
    }

    @Test func theSameProfileGetsTheSameHistoryBack() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            let first = memory.history(of: ana)
            first.record(entry(at: 900))
            // Two readers of one profile must not drift apart.
            #expect(memory.history(of: ana).entry(of: film)?.position == 900)
        }
    }

    @Test func aForgottenProfileLeavesNothingAndTheOthersAreUntouched() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            memory.history(of: ana).record(entry(at: 1200))
            memory.trackChoices(of: ana).keep(TrackChoice(subtitles: .off), for: "tt0083658")
            memory.history(of: .everyone).record(entry(at: 300))
            memory.forget(ana)
            #expect(memory.history(of: ana).entries().isEmpty)
            #expect(memory.trackChoices(of: ana).choice(for: "tt0083658") == nil)
            #expect(defaults.object(forKey: "watchHistory.3F2A") == nil)
            #expect(defaults.object(forKey: "trackChoices.3F2A") == nil)
            #expect(DefaultsProfileMemory(defaults: defaults).history(of: .everyone).entry(of: film)?.position == 300)
        }
    }

    @Test func theListIsEachProfilesOwnAndGoesWithIt() {
        withDefaults { defaults in
            let blade = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
            let memory = DefaultsProfileMemory(defaults: defaults)
            memory.myList(of: ana).add(blade)
            #expect(memory.myList(of: .everyone).titles().isEmpty)
            memory.myList(of: .everyone).add(Title(id: "tt0108778", kind: .series, name: "Friends"))
            #expect(DefaultsProfileMemory(defaults: defaults).myList(of: ana).titles() == [blade])
            memory.forget(ana)
            #expect(memory.myList(of: ana).titles().isEmpty)
            #expect(defaults.object(forKey: "myList.3F2A") == nil)
            #expect(memory.myList(of: .everyone).contains("tt0108778"))
            // Clearing what was watched is not clearing the list.
            memory.history(of: .everyone).forgetAll()
            #expect(memory.myList(of: .everyone).contains("tt0108778"))
        }
    }

    @Test func whatIsWaitedForIsEachProfilesOwnAndGoesWithIt() {
        withDefaults { defaults in
            let ultraman = Title(id: "tt0204714", kind: .film, name: "Ultraman")
            let memory = DefaultsProfileMemory(defaults: defaults)
            memory.waitList(of: ana).wait(for: ultraman)
            #expect(memory.waitList(of: .everyone).waiting().isEmpty)
            #expect(DefaultsProfileMemory(defaults: defaults).waitList(of: ana).waiting() == [ultraman])
            memory.waitList(of: ana).came(["tt0204714"])
            memory.forget(ana)
            #expect(memory.waitList(of: ana).waiting().isEmpty && memory.waitList(of: ana).arrived().isEmpty)
            #expect(defaults.object(forKey: "waitingFor.3F2A") == nil && defaults.object(forKey: "arrived.3F2A") == nil)
        }
    }

    @Test func howTheListsPageWasLeftIsEachProfilesOwnAndGoesWithIt() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            let byName = ListArrangement(order: .name, kinds: .films)
            #expect(memory.listArrangement(of: ana).arrangement() == .standard)
            memory.listArrangement(of: ana).keep(byName)
            #expect(DefaultsProfileMemory(defaults: defaults).listArrangement(of: ana).arrangement() == byName)
            #expect(memory.listArrangement(of: .everyone).arrangement() == .standard)
            // The first profile's is under the bare key; the standard one is kept as nothing.
            memory.listArrangement(of: .everyone).keep(ListArrangement(order: .name))
            #expect(defaults.dictionary(forKey: "myListPage")?["order"] as? String == "name")
            memory.listArrangement(of: .everyone).keep(.standard)
            #expect(defaults.object(forKey: "myListPage") == nil)
            defaults.set(["order": "sideways", "kinds": 7], forKey: "myListPage")
            #expect(memory.listArrangement(of: .everyone).arrangement() == .standard)
            // Clearing the list is not forgetting how its page was left; removing the profile is.
            memory.myList(of: ana).forgetAll()
            #expect(memory.listArrangement(of: ana).arrangement() == byName)
            memory.forget(ana)
            #expect(memory.listArrangement(of: ana).arrangement() == .standard)
            #expect(defaults.object(forKey: "myListPage.3F2A") == nil)
        }
    }

    @Test func theLookOfTheSubtitlesIsEachProfilesOwnAndGoesWithIt() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            #expect(memory.subtitleLook(of: ana).look() == .standard)
            memory.subtitleLook(of: ana).keep(SubtitleLook(size: .large, hasBackground: true))
            #expect(DefaultsProfileMemory(defaults: defaults).subtitleLook(of: ana).look() == SubtitleLook(size: .large, hasBackground: true))
            #expect(memory.subtitleLook(of: .everyone).look() == .standard)
            defaults.set("not a look", forKey: "subtitleLook")
            #expect(memory.subtitleLook(of: .everyone).look() == .standard)
            memory.forget(ana)
            #expect(memory.subtitleLook(of: ana).look() == .standard)
            #expect(defaults.object(forKey: "subtitleLook.3F2A") == nil)
        }
    }

    @Test func whetherIntrosAreSkippedByThemselvesIsAProfilesOwnAndGoesWithIt() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            // A press for everybody until somebody turns it on.
            #expect(!memory.introSkipping(of: ana).skipsByItself())
            #expect(!memory.introSkipping(of: .everyone).skipsByItself())
            memory.introSkipping(of: ana).keep(true)
            #expect(DefaultsProfileMemory(defaults: defaults).introSkipping(of: ana).skipsByItself())
            #expect(!memory.introSkipping(of: .everyone).skipsByItself())
            #expect(defaults.object(forKey: "introSkipping") == nil && defaults.bool(forKey: "introSkipping.3F2A"))
            memory.introSkipping(of: .everyone).keep(true)
            memory.introSkipping(of: .everyone).keep(false)
            #expect(!memory.introSkipping(of: .everyone).skipsByItself())
            memory.forget(ana)
            #expect(!memory.introSkipping(of: ana).skipsByItself())
            #expect(defaults.object(forKey: "introSkipping.3F2A") == nil)
        }
    }

    @Test func whatAProfileReadsIsItsOwnAndGoesWithIt() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            // English for everybody until somebody chooses: what was on before a profile had a language.
            #expect(memory.subtitleLanguage(of: ana).language() == .language("en"))
            memory.subtitleLanguage(of: ana).keep(.language("ro"))
            #expect(DefaultsProfileMemory(defaults: defaults).subtitleLanguage(of: ana).language() == .language("ro"))
            #expect(memory.subtitleLanguage(of: .everyone).language() == .standard)
            memory.subtitleLanguage(of: .everyone).keep(.off)
            #expect(memory.subtitleLanguage(of: .everyone).language() == .off)
            #expect(defaults.string(forKey: "subtitleLanguage") == "off")
            defaults.set(["not": "a language"], forKey: "subtitleLanguage")
            #expect(memory.subtitleLanguage(of: .everyone).language() == .standard)
            memory.forget(ana)
            #expect(memory.subtitleLanguage(of: ana).language() == .standard)
            #expect(defaults.object(forKey: "subtitleLanguage.3F2A") == nil)
        }
    }

    @Test func anOldPositionBelongsToTheFirstProfileOnly() {
        withDefaults { defaults in
            defaults.set(["tt0083658": [183.0, 1_000.0]], forKey: DefaultsWatchHistory.legacyKey)
            let memory = DefaultsProfileMemory(defaults: defaults)
            #expect(memory.history(of: .everyone).entry(of: film)?.resumePosition == 183)
            #expect(memory.history(of: ana).entry(of: film) == nil)
            // Another profile's clearing leaves it alone.
            memory.history(of: ana).forgetAll()
            #expect(memory.history(of: .everyone).entry(of: film)?.resumePosition == 183)
        }
    }

    // MARK: a profile a server knows by another id

    @Test func aProfileAdoptedUnderAnotherIdKeepsWhatWasRememberedForIt() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            memory.history(of: ana).record(entry(at: 1200))
            memory.myList(of: ana).add(Title(id: "tt0083658", kind: .film, name: "Blade Runner"))
            let theirs = Profile(id: "S1", name: "Ana", colour: 4)
            memory.adopt(theirs.id, for: ana)
            #expect(memory.history(of: theirs).entry(of: film)?.position == 1200)
            #expect(memory.myList(of: theirs).contains("tt0083658"))
            // At the next launch too: nothing was moved, the id leads to the same keys.
            let later = DefaultsProfileMemory(defaults: defaults)
            #expect(later.history(of: theirs).entry(of: film)?.position == 1200)
            // And it goes with the profile it now is.
            later.forget(theirs)
            #expect(DefaultsProfileMemory(defaults: defaults).history(of: theirs).entries().isEmpty)
            #expect(DefaultsProfileMemory(defaults: defaults).history(of: ana).entries().isEmpty)
            #expect((defaults.dictionary(forKey: DefaultsProfileMemory.scopesKey) ?? [:]).isEmpty)
        }
    }

    @Test func theFirstProfileAdoptedUnderAnotherIdKeepsWhatWasKeptBeforeThereWereProfiles() {
        withDefaults { defaults in
            DefaultsWatchHistory(defaults: defaults).record(entry(at: 900))
            let memory = DefaultsProfileMemory(defaults: defaults)
            let theirs = Profile(id: "S1", name: "Everyone", colour: 0)
            memory.adopt(theirs.id, for: .everyone)
            #expect(DefaultsProfileMemory(defaults: defaults).history(of: theirs).entry(of: film)?.position == 900)
            // A profile adopted under its own id is as it was.
            memory.adopt(ana.id, for: ana)
            #expect((defaults.dictionary(forKey: DefaultsProfileMemory.scopesKey) as? [String: String]) == ["S1": ""])
        }
    }

    // MARK: what a server was told

    @Test func whatAServerWasToldComesBackAsItWasAndNothingKeptIsNothingTold() {
        withDefaults { defaults in
            #expect(DefaultsProfileTelling(defaults: defaults).load() == ProfileTelling())
            let telling = ProfileTelling(sentTo: "0a1b2c", untoldKept: ["3F2A", "everyone"], untoldRemoved: ["0WL"],
                                         standingOf: "0a1b2c", isAGuests: true, guestWasTold: true)
            DefaultsProfileTelling(defaults: defaults).save(telling)
            #expect(DefaultsProfileTelling(defaults: defaults).load() == telling)
            defaults.set("not that", forKey: DefaultsProfileTelling.key)
            #expect(DefaultsProfileTelling(defaults: defaults).load() == ProfileTelling())
        }
    }

    /// The sentence a guest is told grows with what a server keeps: one
    /// who read an earlier one was told less, and is told again.
    @Test func aGuestWhoReadAnEarlierSentenceWasNotToldTheOneThatStands() throws {
        try withDefaultsThrowing { defaults in
            // As a build wrote it that told the profiles' names alone.
            let earlier = #"{"sentTo":"0a1b2c","kept":[],"removed":[],"standingOf":"0a1b2c","guest":true,"told":true}"#
            defaults.set(Data(earlier.utf8), forKey: DefaultsProfileTelling.key)
            let read = DefaultsProfileTelling(defaults: defaults).load()
            #expect(read == ProfileTelling(sentTo: "0a1b2c", standingOf: "0a1b2c", isAGuests: true, guestWasTold: false))
            var told = read
            told.guestWasTold = true
            DefaultsProfileTelling(defaults: defaults).save(told)
            #expect(DefaultsProfileTelling(defaults: defaults).load().guestWasTold)
            let written = try #require(defaults.data(forKey: DefaultsProfileTelling.key).flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
            #expect(written["sentence"] as? Int == ProfileTelling.sentence && ProfileTelling.sentence == 4)
            // As a build wrote it that told of the plays too, and of no
            // list and no choices.
            let third = #"{"sentTo":"0a1b2c","kept":[],"removed":[],"standingOf":"0a1b2c","guest":true,"told":true,"sentence":3}"#
            defaults.set(Data(third.utf8), forKey: DefaultsProfileTelling.key)
            #expect(!DefaultsProfileTelling(defaults: defaults).load().guestWasTold)
            // As a build wrote it that told of the places too, and of no
            // list of plays.
            let second = #"{"sentTo":"0a1b2c","kept":[],"removed":[],"standingOf":"0a1b2c","guest":true,"told":true,"sentence":2}"#
            defaults.set(Data(second.utf8), forKey: DefaultsProfileTelling.key)
            #expect(!DefaultsProfileTelling(defaults: defaults).load().guestWasTold)
        }
    }

    // MARK: what a server was told of where films stand

    @Test func whatAServerWasToldOfPlacesIsKeptAProfileAndGoesWithIt() {
        withDefaults { defaults in
            let memory = DefaultsProfileMemory(defaults: defaults)
            #expect(memory.standingTelling(of: ana).load() == StandingTelling())
            let episode = Playable.episode(seriesID: "tt0108778", season: 10, number: 1)
            let telling = StandingTelling(server: "0a1b2c", mark: "3f9a1c0b7d2e4f60-42", toldUpTo: Date(timeIntervalSince1970: 1_897_000_000.5),
                                          forgotten: [.init(playable: film, at: Date(timeIntervalSince1970: 1_897_000_100)),
                                                      .init(playable: episode, at: Date(timeIntervalSince1970: 1_897_000_200))])
            memory.standingTelling(of: ana).save(telling)
            #expect(DefaultsProfileMemory(defaults: defaults).standingTelling(of: ana).load() == telling)
            // Another profile's is its own, the first one's among them.
            #expect(memory.standingTelling(of: .everyone).load() == StandingTelling())
            memory.standingTelling(of: .everyone).save(StandingTelling(server: "0a1b2c", mark: "0"))
            #expect(memory.standingTelling(of: ana).load() == telling)
            // It follows a profile that a server knows by another id, and goes with one that is removed.
            memory.adopt("S1", for: ana)
            #expect(memory.standingTelling(of: Profile(id: "S1", name: "Ana", colour: 1)).load() == telling)
            memory.forget(Profile(id: "S1", name: "Ana", colour: 1))
            #expect(DefaultsProfileMemory(defaults: defaults).standingTelling(of: Profile(id: "S1", name: "Ana", colour: 1)).load() == StandingTelling())
            #expect(memory.standingTelling(of: .everyone).load().mark == "0")
            // Anything else under the key is nothing kept, and what was taken out is not kept for ever.
            defaults.set("not that", forKey: DefaultsStandingTelling.key)
            #expect(DefaultsStandingTelling(defaults: defaults).load() == StandingTelling())
            let many = (1...250).map { StandingTelling.Forgotten(playable: .episode(seriesID: "tt0108778", season: 1, number: $0), at: Date(timeIntervalSince1970: Double($0))) }
            DefaultsStandingTelling(defaults: defaults).save(StandingTelling(forgotten: many))
            #expect(DefaultsStandingTelling(defaults: defaults).load().forgotten == Array(many.suffix(DefaultsStandingTelling.forgottenLimit)))
        }
    }

    /// What this device's own play left, and the server has not heard, is
    /// still a play when the app is opened again: it is kept with the rest,
    /// the newest of it, and read as none from what a build kept that knew
    /// of none.
    @Test func whatAPlayLeftAndWasNotToldIsKept() {
        withDefaults { defaults in
            let episode = Playable.episode(seriesID: "tt0108778", season: 10, number: 1)
            let telling = StandingTelling(server: "0a1b2c", mark: "0", played: [film: Date(timeIntervalSince1970: 1_897_000_100.25), episode: Date(timeIntervalSince1970: 1_897_000_200)])
            DefaultsStandingTelling(defaults: defaults).save(telling)
            #expect(DefaultsStandingTelling(defaults: defaults).load() == telling)
            let before = #"{"server":"0a1b2c","mark":"0","forgotten":[]}"#
            defaults.set(Data(before.utf8), forKey: DefaultsStandingTelling.key)
            #expect(DefaultsStandingTelling(defaults: defaults).load() == StandingTelling(server: "0a1b2c", mark: "0"))
            let many = (1...250).reduce(into: [Playable: Date]()) { all, number in
                all[.episode(seriesID: "tt0108778", season: 1, number: number)] = Date(timeIntervalSince1970: Double(number))
            }
            DefaultsStandingTelling(defaults: defaults).save(StandingTelling(played: many))
            let kept = DefaultsStandingTelling(defaults: defaults).load().played
            #expect(kept.count == DefaultsStandingTelling.playedLimit && kept.values.min() == Date(timeIntervalSince1970: 51))
        }
    }

    private func withDefaultsThrowing(_ body: (UserDefaults) throws -> Void) throws {
        let suite = "profiles-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }
}
