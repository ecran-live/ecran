import Domain
import EcranPlayer
import Foundation
import Networking
import Observation
import Phrasebook
import Playback
import Presentation
import Storage
import SwiftUI
import Trakt
import TVServices

/// The composition root: the one place that knows which adapter stands
/// behind each port. Views ask it for their screen models and never see
/// an adapter. The adapters of the server are not named here: the root
/// is handed how a server is joined and spoken to (`ServerJoining`) by
/// whoever makes it.
@MainActor
@Observable
final class Dependencies {
    let options: LaunchOptions
    /// Which language the app speaks: one answer for this Apple TV,
    /// changed in the settings. Every screen model below is given its
    /// phrasebook, and knows of no language.
    let language: LanguageModel
    let session: SessionModel
    /// Who is watching: it decides whose history, whose list and whose
    /// choices of sound and subtitles every screen model below is given.
    let profiles: ProfilesModel
    /// Whether the connection's numbers are on the screen: one answer
    /// for this Apple TV, changed in the settings.
    let connection: ConnectionDetailsModel
    /// Whether the TV set is asked to follow each file: off until somebody turns it on.
    let tvMatching: TVMatchingModel
    /// Whether a long sitting ends in "Are you still watching?": off until somebody turns it on.
    let stillWatching: StillWatchingModel
    /// The sitting, from one episode's player to the next one's.
    private let sitting: SittingKeeper
    /// Which keyboard the search is typed on: one answer for this Apple
    /// TV, changed in the settings.
    let keyboard: SearchKeyboardModel

    /// The ways to the server the app is connected to.
    private let server: any ServerWays
    /// How a server is joined: the pages that do it.
    private let joining: ServerJoining
    /// How every download of a play is run: the downloader's own
    /// numbers, and what this server sends in place of a file.
    private let tuning: Downloader.Tuning
    private let catalogue: any Catalogue
    /// The same, as what is told which server's catalogue a title's page
    /// and every picture are asked of; and where that server's pictures
    /// are kept on this device.
    private let catalogueTogether: CatalogueTogether
    private let serverPictures: ServerPictures
    private let log: any EventLog
    /// On the console for whoever is attached, and in a file on the device
    /// for afterwards. One for the app: the ways that join a server are
    /// made before this root is, and write in the same one.
    static let eventLog: any EventLog = EventLogs([StderrLog(), KeptLog(directory:
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("logs", isDirectory: true))])
    private let userAgent: String
    /// Where one file is kept between plays: the next episode, fetched
    /// while the one before it plays. One for the app, given to every
    /// engine.
    private let shelf = FileShelf()
    /// The TV set's mode, for every play: it knows what the play before asked for.
    let display = SystemDisplay()
    /// A browse page keeps its rows for as long as the app runs and the
    /// same profile watches under the same name, in the same language.
    @ObservationIgnored private var browse: [BrowsePage: BrowseModel] = [:]
    /// The server the home page was last opened on.
    @ObservationIgnored private var joined: ServerLink?
    @ObservationIgnored private var browseIsFor: [String?] = []
    /// What the server last said has nothing to play: the browse pages
    /// write it, a title's page reads it. One for the app.
    private let missing = MissingTitles()
    /// Finds out what came of the titles whoever is watching waits
    /// for: one for as long as the browse pages are theirs.
    @ObservationIgnored private var arrivals: Arrivals?
    /// Where the home page leaves its "Continue watching" row for the
    /// Apple TV's own home screen, which is told when it changed. One
    /// for the app: the home screen has one row, whoever watches.
    private let topShelf = GroupTopShelf(changed: { TVTopShelfContentProvider.topShelfContentDidChange() })

    /// The service the watch history is shared with:
    /// Trakt, by the app this build was registered as. Nil where the
    /// build names none: nothing is told and nothing is read.
    private let sharingService: (any HistorySharing)?
    /// What goes to and comes from that service for one profile: its
    /// account, what its plays tell, what is read back. One of each per
    /// profile for as long as the app runs.
    private struct ProfileSharing {
        let plays: SharedPlays
        let elsewhere: Elsewhere
    }

    @ObservationIgnored private var sharings: [String: ProfileSharing] = [:]

    /// Where the films and episodes of one profile stand, kept together
    /// with what one server keeps of it for its people's other devices.
    private struct Watcher: Hashable {
        let link: ServerLink
        let profile: String
    }

    /// One for each server and profile for as long as the app runs: each
    /// knows what it told and when.
    @ObservationIgnored private var togethers: [Watcher: StandingsTogether] = [:]

    /// That of whoever is watching, on the server the home page was last
    /// opened on; nil where that server keeps no such thing, and before
    /// the home page was opened.
    private var together: StandingsTogether? {
        guard let joined else { return nil }
        let watcher = Watcher(link: joined, profile: profiles.current.id)
        if let made = togethers[watcher] { return made }
        guard let keeping = server.standings(on: joined) else { return nil }
        let made = StandingsTogether(keeping: keeping, profile: watcher.profile, history: profiles.history, kept: profiles.standingTelling,
                                     catalogue: catalogue, log: log)
        togethers[watcher] = made
        return made
    }

    /// The history of whoever is watching, as every page and a play are
    /// handed it: this Apple TV's own, with what is kept or taken out
    /// through it told to the server behind it, where the server keeps
    /// where its people's films stand.
    private var history: any WatchHistory { together?.told ?? profiles.history }

    /// What a press does for one profile, as one server says it in one
    /// language: one for as long as the app runs.
    private struct Asker: Hashable {
        let watcher: Watcher
        let language: AppLanguage
    }

    @ObservationIgnored private var nextTogethers: [Asker: NextTogether] = [:]

    /// What a press does for whoever is watching, as the server the
    /// library was last opened on says it: what there is to go on with,
    /// what a title's Play means, what follows an episode and what was
    /// finished. Nil where that server says none of it at all, and
    /// before the library was opened: the pages then read the history by
    /// the app's own rules. Where the server keeps where its people's
    /// films stand, it is told what this device has to tell before it is
    /// asked.
    private var next: NextTogether? {
        guard let joined else { return nil }
        let asker = Asker(watcher: Watcher(link: joined, profile: profiles.current.id), language: language.language)
        if let made = nextTogethers[asker] { return made }
        guard let keeping = server.next(on: joined, in: asker.language) else { return nil }
        let together = together
        let made = NextTogether(keeping: keeping, profile: asker.watcher.profile, tellFirst: { await together?.tellNow() }, log: log)
        nextTogethers[asker] = made
        return made
    }
    private var waitList: any WaitList { profiles.waitList }

    /// The list of one profile and what it chose, each kept together with
    /// what one server keeps of it for its people's other devices: one
    /// of each for a server and a profile, for as long as the app runs.
    @ObservationIgnored private var listTogethers: [Watcher: ListTogether] = [:]
    @ObservationIgnored private var choicesTogethers: [Watcher: ChoicesTogether] = [:]

    /// That of whoever is watching, on the server the home page was last
    /// opened on; nil where that server keeps no list, and before
    /// the home page was opened.
    private var listTogether: ListTogether? {
        guard let joined else { return nil }
        let watcher = Watcher(link: joined, profile: profiles.current.id)
        if let made = listTogethers[watcher] { return made }
        guard let keeping = server.list(on: joined) else { return nil }
        let made = ListTogether(keeping: keeping, profile: watcher.profile, list: profiles.myList, kept: profiles.listTelling,
                                catalogue: catalogue, log: log)
        listTogethers[watcher] = made
        return made
    }

    private var choicesTogether: ChoicesTogether? {
        guard let joined else { return nil }
        let watcher = Watcher(link: joined, profile: profiles.current.id)
        if let made = choicesTogethers[watcher] { return made }
        guard let keeping = server.choices(on: joined) else { return nil }
        let made = ChoicesTogether(keeping: keeping, profile: watcher.profile, tracks: profiles.trackChoices, look: profiles.subtitleLook,
                                   language: profiles.subtitleLanguage, intros: profiles.introSkipping, kept: profiles.choiceTelling, log: log)
        choicesTogethers[watcher] = made
        return made
    }

    /// The list of whoever is watching and what they chose, as every page
    /// and a play are handed them: this Apple TV's own, with what is put on,
    /// taken off or chosen through them told to the server behind it,
    /// where the server keeps them for its people's other devices.
    private var myList: any MyList { listTogether?.told ?? profiles.myList }
    private var trackChoices: any TrackChoices { choicesTogether?.tracks ?? profiles.trackChoices }
    private var subtitleLook: any SubtitleLookStore { choicesTogether?.look ?? profiles.subtitleLook }
    private var subtitleLanguage: any SubtitleLanguageStore { choicesTogether?.language ?? profiles.subtitleLanguage }
    private var introSkipping: any IntroSkippingStore { choicesTogether?.intros ?? profiles.introSkipping }
    /// What the titles' files were found to be: for the TV set to be asked ahead.
    private let pictures: any PictureMemory = DefaultsPictureMemory()
    /// Where the files were read when they last played, for the next play of each.
    private let places: any PlaceMemory = DefaultsPlaceMemory()

    /// `joining`: how this build joins a server and speaks to it.
    init(options: LaunchOptions, joining: ServerJoining) {
        self.options = options
        let bundle = Bundle.main
        let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        log = Self.eventLog
        log.note("app: version \(version) (\(bundle.infoDictionary?["CFBundleVersion"] as? String ?? "?"))")
        let bundleID = bundle.bundleIdentifier ?? "live.ecran.app"
        // An app this build replaces (Config/App.xcconfig,
        // `HANDOVER_FROM`): what it left is taken in here, before
        // anything below reads the preferences.
        if let before = (bundle.infoDictionary?["HandoverFrom"] as? String)?.trimmingCharacters(in: .whitespaces), !before.isEmpty {
            TakingOver.run(source: GroupHandover(group: "group.\(before)", service: before),
                           keep: DefaultsHandoverKeep(service: bundleID), link: joining.store(bundleID), log: log)
        }
        userAgent = "Ecran-tvOS/\(version)"
        let http = URLSessionHTTPClient(userAgent: userAgent)
        // The catalogue is the server's own, and nobody else's: the app is
        // told which server's when the library opens on one (`catalogueIs`).
        let together = CatalogueTogether()
        catalogue = together
        catalogueTogether = together
        serverPictures = ServerPictures(directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("pictures", isDirectory: true))
        ImageStore.shared.server = serverPictures
        // What a server's ways ask to have kept, likewise for an hour; a
        // list past its hour and not a day old is given at once all the
        // same, and a newer one fetched behind it.
        let kept = CachingHTTPClient(base: http, directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                                         .appendingPathComponent("kept", isDirectory: true),
                                     freshFor: 3600, givenOldFor: 24 * 3600)
        // The ways to the server are made by whoever made this root: it
        // names no adapter of a server itself.
        let server = joining.ways(http, kept)
        self.server = server
        self.joining = joining
        // What that server sends in place of a file, for every download.
        var tuning = Downloader.Tuning()
        tuning.refusal = { answered, requested in
            server.refusal(answered: answered, requested: requested).map { (instead: $0.instead, changed: $0.changed) }
        }
        // And what it says where it sends nothing, for one that says it.
        if let words = server.playWords {
            tuning.word = { status, body in words(status, body).flatMap { Downloader.Word(rawValue: $0.rawValue) } }
        }
        self.tuning = tuning
        let language = LanguageModel(store: DefaultsLanguage(), log: log, server: { server.phrases(in: $0) })
        self.language = language
        // These three outlive a change of the language: they ask for
        // the phrasebook each time they say something.
        let phrases: Phrases = { language.phrasebook }
        let profiles = ProfilesModel(store: DefaultsProfileStore(), memory: DefaultsProfileMemory(keychainService: bundleID),
                                     telling: DefaultsProfileTelling(), log: log, phrases: phrases)
        self.profiles = profiles
        // The id of the app this build is to Trakt: the build's own
        // (Config/Local.xcconfig, `TRAKT_CLIENT_ID`), or a run's from
        // the launch arguments. It is no secret, and it is not logged.
        let traktID = [options.traktClientID, bundle.infoDictionary?["TraktClientID"] as? String]
            .compactMap { $0?.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
        let agent = "Ecran-tvOS/\(version)"
        sharingService = options.pretendsSharing ? PretendedSharing()
            : traktID.map { TraktSharing(clientID: $0, exchange: URLSessionHTTPExchange(userAgent: agent)) }
        if options.pretendsSharing {
            log.note("sharing: pretended for this run: a code is shown that nobody can enter, and nothing is told or read")
        } else if traktID == nil {
            log.note("sharing: this build names no Trakt app: nothing is told to Trakt and nothing is read from it")
        } else {
            let signedIn = profiles.sharing.account() != nil
            log.note("sharing: this build has its Trakt app; \(signedIn ? "\(profiles.current.name) is signed in" : "\(profiles.current.name) is not signed in")")
        }
        connection = ConnectionDetailsModel(store: DefaultsConnectionDetails(), log: log, phrases: phrases)
        tvMatching = TVMatchingModel(store: DefaultsTVMatching(), log: log, phrases: phrases)
        let stillWatching = StillWatchingModel(store: DefaultsStillWatching(), log: log, phrases: phrases)
        self.stillWatching = stillWatching
        // An experiment from the launch arguments: a sitting that is long sooner.
        sitting = SittingKeeper(rule: options.stillWatchingRule ?? .standard) { stillWatching.asks }
        keyboard = SearchKeyboardModel(store: DefaultsSearchKeyboard(), log: log, phrases: phrases)
        let session = SessionModel(store: joining.store(bundleID), log: log)
        self.session = session
        server.whenParted { from, left in
            Task { @MainActor in session.part(from: from, left: left) }
        }
        server.whenAnotherAnswers { on in
            Task { @MainActor in session.anotherAnswers(on: on) }
        }
        if let launched = joining.launched(.standard, log) {
            session.connect(launched)
        }
        if let name = options.addProfile, case .refused(let why) = profiles.add(named: name) {
            log.note("launch: -addProfile added nobody: \(why)")
        }
        if let name = options.profile, !profiles.choose(named: name) {
            log.note("launch: -profile names nobody on this Apple TV; \(profiles.current.name) goes on")
        }
        if !topShelf.isShared {
            log.note("top shelf: this build was signed without the group it shares with the home screen; nothing is left there")
        }
        // Cleanup at launch as well as on exit. tvOS may
        // never deliver the exit, and a killed play leaves its file behind.
        let left = ByteStore.removeAll()
        if left.files > 0 {
            log.note(String(format: "launch: removed %d file(s) a play left behind, %.1f MB", left.files, Double(left.bytes) / 1e6))
        }
    }

    /// What every screen model made from here on says.
    private var phrases: Phrasebook { language.phrasebook }

    /// The page that joins a server (`ServerJoining.page`): the first
    /// page while there is none, and the settings' way to another.
    func joiningPage(onCancel: (() -> Void)?, onJoined: @escaping () -> Void) -> AnyView {
        joining.page(onCancel, onJoined)
    }

    /// What an Apple TV says of a server that has no owner yet, and asks
    /// it by: `firstStart` says where such a server stands. No word is
    /// proved here, and no page shown.
    func firstStartModel(of chosen: FindServerModel.Chosen, by firstStart: any FirstStarting) -> FirstStartModel {
        FirstStartModel(server: chosen, firstStart: firstStart, log: log, phrases: language.phrasebook)
    }

    /// Whether the server the app is connected to has pages of its own,
    /// which its owner manages it by, and this Apple TV is no guest's. An
    /// Apple TV can show no such page: its settings say where one is
    /// shown.
    var serverIsManagedElsewhere: Bool {
        guard !profiles.isAGuests, let link = session.link else { return false }
        return server.pages(on: link) != nil
    }

    /// The page of a server that no longer takes this Apple TV, or at whose
    /// address another answers; nil where
    /// this build's kind of server has none, and is joined as any other.
    func partedPage(_ link: ServerLink, another: Bool) -> AnyView? {
        joining.parted?(link, another)
    }

    func searchModel() -> SearchModel {
        SearchModel(catalogue: catalogue, list: myList, history: history, log: log, phrases: phrases)
    }

    /// The page of the whole list of whoever is watching.
    func myListModel() -> MyListModel {
        MyListModel(list: myList, kept: profiles.listArrangement, log: log, viewer: profiles.viewerName, phrases: phrases)
    }

    /// The page of what whoever is watching has finished.
    func watchedModel() -> WatchedModel {
        WatchedModel(history: history, next: next, log: log, viewer: profiles.viewerName, phrases: phrases)
    }

    /// What whoever is watching reads and how it looks, away from a play.
    func subtitleStyleModel() -> SubtitleStyleModel {
        SubtitleStyleModel(store: subtitleLook, language: subtitleLanguage, log: log,
                           viewer: profiles.viewerName, phrases: phrases)
    }

    /// What whoever is watching shares with Trakt, as the settings show it.
    func sharingModel() -> SharingModel {
        SharingModel(keep: profiles.sharing, service: sharingService, log: log, viewer: profiles.current.name, phrases: phrases,
                     signedIn: { [weak self] in
                         // Signed in: what the account played elsewhere is read at once.
                         Task { await self?.bringFromElsewhere(anyway: true) }
                     })
    }

    /// The sharing of whoever is watching; nil where the build names no service.
    private var sharing: ProfileSharing? {
        guard let service = sharingService else { return nil }
        let profile = profiles.current
        if let made = sharings[profile.id] { return made }
        let keep = profiles.sharing
        let account = SharedAccount(keep: keep, service: service, log: log, viewer: profile.name)
        let made = ProfileSharing(plays: SharedPlays(account: account, keep: keep, service: service, log: log),
                                  elsewhere: Elsewhere(account: account, keep: keep, service: service, history: profiles.history,
                                                       catalogue: catalogue, log: log))
        sharings[profile.id] = made
        return made
    }

    /// What whoever is watching finished or left on other devices is
    /// taken into this Apple TV's history, where their profile is
    /// signed in and something changed there. True: the history
    /// changed, and the home page's rows are to be read again.
    @discardableResult
    func bringFromElsewhere(anyway: Bool = false) async -> Bool {
        guard let sharing else { return false }
        let changed = await sharing.elsewhere.look(anyway: anyway).changedTheHistory
        if changed, anyway, let home = browse[.home] { await home.refreshContinuing() }
        return changed
    }

    /// Where the films of whoever is watching stand on their other
    /// devices is taken into this Apple TV's history, where the server
    /// keeps it: what was left there goes on here at its minute.
    /// `anyway`: the home page was opened or the app is in front again;
    /// else no more often than once a minute. True: the history changed,
    /// and the rows that show it are to be read again.
    @discardableResult
    func lookAtWhereFilmsStand(anyway: Bool = false) async -> Bool {
        guard let together else { return false }
        return await together.look(anyway: anyway).changedTheHistory
    }

    /// Whether intros are gone past by themselves for whoever is watching.
    func introSkippingModel() -> IntroSkippingModel {
        IntroSkippingModel(store: introSkipping, log: log, viewer: profiles.viewerName, phrases: phrases)
    }

    /// The page that adds a profile, or changes one.
    func profileEditModel(_ purpose: ProfileEditModel.Purpose) -> ProfileEditModel {
        ProfileEditModel(purpose: purpose, profiles: profiles, phrases: phrases)
    }

    /// What whoever is watching put on their list, took off it and chose
    /// on their other devices is taken into this Apple TV's own, where the
    /// server keeps it. `anyway`: the home page was opened or the app is in
    /// front again; else no more often than once a minute. True: the list
    /// changed, and what shows it is to be read again.
    @discardableResult
    func lookAtTheListAndTheChoices(anyway: Bool = false) async -> Bool {
        let list = listTogether, choices = choicesTogether
        async let chosen = choices?.look(anyway: anyway)
        let changed = await list?.look(anyway: anyway).changedTheList ?? false
        _ = await chosen
        return changed
    }

    /// Who watches is brought together with the server's profiles, where
    /// the server the home page was last opened on keeps any: a profile
    /// made on another device is here, and one made here is there.
    func lookAtWhoWatches() async {
        guard let joined else { return }
        await profiles.look(at: server.people(on: joined))
    }


    /// The catalogue of the server the library is open on, in the language
    /// the app speaks: a title's page and every picture are asked of it
    /// from now on, and of the catalogue the app had before on a server
    /// that keeps none.
    private func catalogueIs(on link: ServerLink) {
        let titles = server.titles(on: link, in: language.language)
        catalogueTogether.look(at: titles)
        serverPictures.use(titles)
    }

    func browseModel(_ page: BrowsePage, on link: ServerLink) -> BrowseModel {
        joined = link
        catalogueIs(on: link)
        let viewer = [profiles.current.id, profiles.viewerName, language.language.rawValue]
        if browseIsFor != viewer {
            browse = [:]
            arrivals = nil
            browseIsFor = viewer
        }
        if let model = browse[page] { return model }
        let arrivals = arrivals ?? Arrivals(waitList: waitList, releases: server.releases(on: link, patience: nil),
                                            missing: missing, log: log)
        self.arrivals = arrivals
        let model = BrowseModel(page: page, catalogue: catalogue,
                                // Kept, and as a title's page asks for them.
                                related: server.related(on: link), serversRows: server.rows(on: link),
                                history: history, list: myList,
                                waitList: waitList, arrivals: arrivals, next: next, missing: missing,
                                topShelf: topShelf,
                                trailers: server.trailers(on: link), log: log,
                                viewer: profiles.viewerName, phrases: phrases, keepsAHistory: server.history(on: link) != nil)
        browse[page] = model
        return model
    }

    /// Whether a series has a new episode, which its poster says wherever
    /// it is drawn: one whose card to go on with says so, as the home
    /// page's row was last said (`BrowseModel.hasNewEpisode`).
    func hasNewEpisode(_ title: Title) -> Bool {
        browse[.home]?.hasNewEpisode(title) ?? false
    }

    /// The trailer in a browse page's large picture: one per page.
    func trailerModel(on link: ServerLink) -> TrailerModel {
        TrailerModel(source: server.trailers(on: link), catalogue: catalogue, log: log)
    }

    func titleModel(for title: Title, on link: ServerLink) -> TitleModel {
        TitleModel(title: title, catalogue: catalogue, history: history, list: myList,
                   waitList: waitList, missing: missing,
                   trailers: server.trailers(on: link),
                   // Kept: a page opened again has its rows at once.
                   related: server.related(on: link), next: next, log: log, phrases: phrases)
    }

    /// A title's trailer over the whole screen, behind its page's "Trailer".
    func trailerPageModel(for trailer: Trailer, name: String) -> TrailerPageModel {
        TrailerPageModel(trailer: trailer, name: name, reads: subtitleLanguage.language(), log: log, phrases: phrases)
    }

    func launchModel(for intent: PlayIntent, on link: ServerLink) -> LaunchModel {
        LaunchModel(intent: intent, source: server.streams(on: link), history: history, log: log,
                    phrases: phrases)
    }

    /// A card of the Apple TV's home screen was pressed (`AppLink`):
    /// the pages that stand over the tabs for it. A play stands alone,
    /// as one started from the home page's own row: Menu leads there.
    /// Empty for an address that is not the app's.
    func routes(opening url: URL) -> [Route] {
        guard let link = AppLink(url: url) else {
            log.note("link: an address that is not the app's was not opened")
            return []
        }
        let opened = OpenedLink(link, history: history, list: myList)
        log.note("link: \(opened.logName), asked for from outside the app")
        switch opened {
        case .play(let intent): return [.play(intent)]
        case .title(let title): return [.title(title)]
        }
    }

    /// The app was left for the Apple TV's home screen: the home page's
    /// "Continue watching" is read again, so that what it leaves for
    /// the home screen has the play that was just left, and not the
    /// row as it stood before it.
    func refreshWhatTheHomeScreenShows() async {
        guard topShelf.isShared, let home = browse[.home] else { return }
        log.note("top shelf: the app was left; what there is to continue watching is read again")
        await home.refreshContinuing()
    }

    /// Menu was pressed on a section's own page, with nothing over it:
    /// where that leads (`AppSection.menuLeadsTo`). Nil: out of the
    /// app, which is the system's to do.
    func menu(on section: AppSection) -> AppSection? {
        guard let next = section.menuLeadsTo else { return nil }
        log.note("tabs: Menu on \(section.logName), back to \(next.logName)")
        return next
    }

    /// Everything this Apple TV remembers of what the profile that is
    /// watching watched, and of how: the sound and the subtitles chosen
    /// for each title. The other profiles keep theirs. Where the server
    /// keeps where that profile's films stand, each is told as taken
    /// out, and goes from the profile's other devices too; where it
    /// keeps the history of the profile's plays, every line of it goes;
    /// and where it keeps what the profile chose, it is told that the
    /// tracks were cleared, and they go from the other devices. Its
    /// list is not cleared by it.
    func clearHistory() {
        history.forgetAll()
        trackChoices.forgetAll()
        played?.forgetAllBehind(of: profiles.current.id, log: log)
        log.note("settings: the watch history and the chosen sound and subtitles of \(profiles.current.name) were cleared")
    }

    /// The history of its people's plays, as the server the tabs were
    /// last opened on keeps it; nil where that server keeps none, and
    /// before the tabs were opened.
    private var played: (any HistoryKeeping)? { joined.flatMap { server.history(on: $0) } }

    /// Whether there is a page of the plays to open.
    var keepsAHistory: Bool { played != nil }

    /// The page of the plays of whoever is watching; nil where the server
    /// keeps none.
    func historyModel() -> HistoryModel? {
        played.map {
            HistoryModel(keeping: $0, profile: profiles.current.id, catalogue: catalogue, log: log, viewer: profiles.viewerName, phrases: phrases)
        }
    }

    func streamsModel(for playable: Playable, on link: ServerLink) -> StreamsModel {
        StreamsModel(playable: playable, source: server.streams(on: link), log: log, phrases: phrases)
    }

    /// One play: its screen model, and what its engine draws into.
    func player(for request: PlaybackRequest, on link: ServerLink) -> PlayerParts {
        let engine: MPVEngine
        if let gigabytes = options.storageBudgetGB {
            // An experiment from the launch arguments: a file kept a part at a time on demand.
            let pretended = DiskBudget(free: Int64(gigabytes * 1e9) + DiskBudget.floorBytes, total: 0)
            engine = MPVEngine(userAgent: userAgent, shelf: shelf, places: places, tuning: tuning) { pretended }
        } else {
            engine = MPVEngine(userAgent: userAgent, shelf: shelf, places: places, tuning: tuning)
        }
        // An experiment from the launch arguments: a set that switches, where there is none.
        // Otherwise the set itself, where the app's setting says to ask it.
        let tvMatching = tvMatching
        let display: any DisplayMatching = options.pretendedTVSwitch.map { PretendedDisplay(seconds: $0) }
            ?? ChosenDisplay(display) { tvMatching.matches }
        let model = PlayerModel(request: request, engine: engine, host: SystemPlaybackHost(), display: display,
                                pictures: pictures, history: history,
                                choices: trackChoices, looks: subtitleLook,
                                reads: subtitleLanguage.language(),
                                skipsIntrosByThemselves: introSkipping.skipsByItself(), catalogue: catalogue,
                                source: server.streams(on: link), tap: server.tap(on: link),
                                skips: server.skips(on: link), sitting: sitting,
                                related: server.related(on: link), elsewhere: PlayTellings([sharing?.plays, together?.plays]),
                                next: next,
                                log: log, phrases: phrases)
        return PlayerParts(request: request, model: model, surface: engine.surface)
    }
}
