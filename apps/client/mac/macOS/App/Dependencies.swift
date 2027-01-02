import Domain
import EcranPlayer
import Foundation
import Networking
import Observation
import Phrasebook
import Playback
import Presentation
import Releases
import Storage
import SwiftUI
import Trakt
import Updating

/// The composition root: the one place that knows which adapter stands
/// behind each port. Views ask it for their screen models and never see
/// an adapter. The adapters of the server are not named here: the root
/// is handed how a server is joined and spoken to (`ServerJoining`) by
/// whoever makes it.
@MainActor
@Observable
final class Dependencies {
    /// Which language the app speaks, as a Mac's app says it. Every
    /// screen model below is given its phrasebook, and knows of no
    /// language and no device.
    let language: LanguageModel
    let session: SessionModel
    /// Who is watching: it decides whose history and whose list every
    /// screen model below is given.
    let profiles: ProfilesModel
    /// Whether a long sitting ends in "Are you still watching?": off
    /// until somebody turns it on in the settings.
    let stillWatching: StillWatchingModel
    /// A newer version of the app itself: what is asked of the update
    /// feed, what is fetched, and what the installer is handed. This
    /// Mac's own: no server is told of it, and it follows no person.
    let updates: UpdatesModel
    /// The settings are to show their part of a newer version: the
    /// menu's "Check for Updates…" and the side bar's line ask for it,
    /// and the settings take it once they show.
    var showsUpdates = false
    /// The installer inside the app, as the quit asks it.
    private let installer: any InstallerReaching

    /// The ways to the server the app is connected to.
    private let server: any ServerWays
    /// How a server is joined: the pages that do it.
    private let joining: ServerJoining
    private let catalogue: any Catalogue
    /// The same, as what is told which server's catalogue a title's page
    /// and every picture are asked of; and where that server's pictures
    /// are kept on this device.
    private let catalogueTogether: CatalogueTogether
    private let serverPictures: ServerPictures
    /// The pages a first start from this Mac left to show, until the
    /// window of the server's pages takes them (`serverPagesModel`).
    @ObservationIgnored private var pagesToBeginAt: ServerPages?
    private let log: any EventLog
    /// On stderr for whoever started the app there, and in a file in the
    /// app's caches for afterwards. One for the app: the ways that join
    /// a server are made before this root is, and write in the same one.
    static let eventLog: any EventLog = EventLogs([StderrLog(), KeptLog(directory:
        ThisApp.caches.appendingPathComponent("logs", isDirectory: true))])
    /// A browse page keeps its rows for as long as the app runs and the
    /// same profile watches under the same name, in the same language.
    @ObservationIgnored private var browse: [BrowsePage: BrowseModel] = [:]
    /// The server the library was last opened on.
    @ObservationIgnored private var joined: ServerLink?
    @ObservationIgnored private var browseIsFor: [String?] = []
    /// The search, typed into at the side bar and shown beside it: one
    /// for as long as the browse pages are whoever's they are.
    @ObservationIgnored private var search: SearchModel?
    /// What the server last said has nothing to play: the browse pages
    /// write it. One for the app.
    private let missing = MissingTitles()
    /// How every download of a play is run: the downloader's own
    /// numbers, and what this server sends in place of a file.
    private let tuning: Downloader.Tuning
    /// Where one file is kept between plays: the next episode, fetched
    /// while the one before it plays. One for the app, given to every
    /// engine.
    private let shelf = FileShelf()
    /// What the titles' files were found to be, and where they were read
    /// when they last played, for the next play of each.
    private let pictures: any PictureMemory = DefaultsPictureMemory(defaults: ThisApp.defaults)
    private let places: any PlaceMemory = DefaultsPlaceMemory(defaults: ThisApp.defaults)
    /// How loud the app plays, from one play to the next: the Mac's
    /// player has a level of its own, under the Mac's.
    private let sounds: any SoundStore = DefaultsSound(defaults: ThisApp.defaults)
    /// The sitting, from one episode's player to the next one's.
    private let sitting: SittingKeeper

    /// The service the watch history is shared with: Trakt, by the app
    /// this build was registered as. Nil where the build names none:
    /// nothing is told and nothing is read.
    private let sharingService: (any HistorySharing)?
    /// What goes to and comes from that service for one profile: what
    /// its plays tell, and what is read back. One of each per profile
    /// for as long as the app runs.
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

    /// That of whoever is watching, on the server the library was last
    /// opened on; nil where that server keeps no such thing, and before
    /// the library was opened.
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
    /// handed it: this Mac's own, with what is kept or taken out through
    /// it told to the server behind it, where the server keeps where its
    /// people's films stand.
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

    /// The list of one profile and what it chose, each kept together with
    /// what one server keeps of it for its people's other devices: one
    /// of each for a server and a profile, for as long as the app runs.
    @ObservationIgnored private var listTogethers: [Watcher: ListTogether] = [:]
    @ObservationIgnored private var choicesTogethers: [Watcher: ChoicesTogether] = [:]

    /// That of whoever is watching, on the server the library was last
    /// opened on; nil where that server keeps no list, and before
    /// the library was opened.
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
    /// and a play are handed them: this Mac's own, with what is put on,
    /// taken off or chosen through them told to the server behind it,
    /// where the server keeps them for its people's other devices.
    private var myList: any MyList { listTogether?.told ?? profiles.myList }
    private var trackChoices: any TrackChoices { choicesTogether?.tracks ?? profiles.trackChoices }
    private var subtitleLook: any SubtitleLookStore { choicesTogether?.look ?? profiles.subtitleLook }
    private var subtitleLanguage: any SubtitleLanguageStore { choicesTogether?.language ?? profiles.subtitleLanguage }
    private var introSkipping: any IntroSkippingStore { choicesTogether?.intros ?? profiles.introSkipping }

    /// `joining`: how this build joins a server and speaks to it.
    init(joining: ServerJoining) {
        log = Self.eventLog
        log.note("app: version \(ThisApp.version) (\(ThisApp.build))")
        let http = URLSessionHTTPClient(userAgent: ThisApp.userAgent)
        // The catalogue is the server's own, and nobody else's: the app is
        // told which server's when the library opens on one (`catalogueIs`).
        let together = CatalogueTogether()
        catalogue = together
        catalogueTogether = together
        serverPictures = ServerPictures(directory: ThisApp.caches.appendingPathComponent("pictures", isDirectory: true))
        ImageStore.shared.server = serverPictures
        // What a server's ways ask to have kept, likewise for an hour; a
        // list past its hour and not a day old is given at once all the
        // same, and a newer one fetched behind it.
        let kept = CachingHTTPClient(base: http, directory: ThisApp.caches.appendingPathComponent("kept", isDirectory: true),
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
        // What the app keeps is kept where `ThisApp` says: its own, or a
        // run's own where the run was started apart.
        let language = LanguageModel(store: DefaultsLanguage(defaults: ThisApp.defaults), log: log, device: .mac, server: { server.phrases(in: $0) })
        self.language = language
        profiles = ProfilesModel(store: DefaultsProfileStore(defaults: ThisApp.defaults),
                                 memory: DefaultsProfileMemory(defaults: ThisApp.defaults, keychainService: ThisApp.keychain),
                                 telling: DefaultsProfileTelling(defaults: ThisApp.defaults), log: log,
                                 phrases: { language.phrasebook })
        // The id of the app this build is to Trakt: the build's own
        // (`Config/Local.xcconfig`, `TRAKT_CLIENT_ID`). It is no secret,
        // and it is not logged.
        sharingService = ThisApp.traktClientID.map {
            TraktSharing(clientID: $0, exchange: URLSessionHTTPExchange(userAgent: ThisApp.userAgent))
        }
        if sharingService == nil {
            log.note("sharing: this build names no Trakt app: nothing is told to Trakt and nothing is read from it")
        } else {
            let signedIn = profiles.sharing.account() != nil
            log.note("sharing: this build has its Trakt app; \(profiles.current.name) is \(signedIn ? "signed in" : "not signed in")")
        }
        let stillWatching = StillWatchingModel(store: DefaultsStillWatching(defaults: ThisApp.defaults), log: log,
                                               phrases: { language.phrasebook })
        self.stillWatching = stillWatching
        sitting = SittingKeeper { stillWatching.asks }
        let session = SessionModel(store: joining.store(ThisApp.keychain), log: log)
        self.session = session
        server.whenParted { from, left in
            Task { @MainActor in session.part(from: from, left: left) }
        }
        server.whenAnotherAnswers { on in
            Task { @MainActor in session.anotherAnswers(on: on) }
        }
        // A newer version of the app itself. The update feed is asked by
        // an ask of its own, which says that an Ecran for a Mac asks and
        // nothing of this one; the image is kept in the app's caches;
        // what was chosen in its preferences. A run apart is no release,
        // whatever its bundle says (`ThisApp.release`): it asks nobody,
        // so no version is ever ready, and nothing is installed over the
        // app as it is used on this Mac.
        let installer = TheInstaller()
        self.installer = installer
        updates = UpdatesModel(own: ThisApp.release,
                               feed: HTTPUpdateFeed(download: URLSessionHTTPDownload(userAgent: UpdateFeed.asker(on: "macOS"))),
                               images: FolderImages(folder: ThisApp.updates),
                               keeping: DefaultsUpdates(defaults: ThisApp.defaults),
                               installer: installer, log: log, phrases: { language.phrasebook },
                               plays: { session.isPlaying },
                               // A press handed the newer version over:
                               // the app ends, and the newer one opens.
                               quits: { NSApp.terminate(nil) })
        // A play that was ended from outside leaves its file behind.
        let left = ByteStore.removeAll()
        if left.files > 0 {
            log.note(String(format: "launch: removed %d file(s) a play left behind, %.1f MB", left.files, Double(left.bytes) / 1e6))
        }
    }

    /// Looks for a newer version of the app for as long as the app runs:
    /// the installer is asked how the app stands where it is, once; then
    /// the update feed where its time has come, looked at every minute.
    /// The kit's model decides when that is, and whether anybody is asked
    /// at all.
    func lookForANewerVersion() async {
        await updates.begin()
        while !Task.isCancelled {
            await updates.tick()
            try? await Task.sleep(for: .seconds(60))
        }
    }

    /// "Check for Updates…": the settings show their part of a newer
    /// version, and the update feed is asked now, where it may be.
    func checkForUpdates() {
        showsUpdates = true
        Task { await updates.askNow() }
    }

    /// The app is asked to quit. Where a quit installs the newer version
    /// that is kept, it is handed to the installer, and `then` is said
    /// once the installer answered, on whatever thread that is. False:
    /// nothing is handed over, and nothing is to be waited for.
    func installAtQuit(then: @escaping @Sendable () -> Void) -> Bool {
        guard let quit = updates.atQuit() else { return false }
        installer.install(quit.handed, opens: false) { answer in
            quit.said(answer)
            then()
        }
        return true
    }

    /// The page that joins a server (`ServerJoining.page`): the first
    /// page while there is none.
    func joiningPage(onCancel: (() -> Void)?, onJoined: @escaping () -> Void) -> AnyView {
        joining.page(onCancel, onJoined)
    }

    /// The server whose own pages the app has a way to now: the pages of
    /// the server it is connected to, unless this Mac is a guest's, who
    /// has none. Nil where there is no way.
    var managedServer: ServerPages? {
        guard !profiles.isAGuests, let link = session.link else { return nil }
        return server.pages(on: link)
    }

    /// The page of a server that has no owner yet, where its word is
    /// typed: `firstStart` is how such a server is made somebody's.
    func firstStartModel(of chosen: FindServerModel.Chosen, by firstStart: any FirstStarting) -> FirstStartModel {
        let server = server
        return FirstStartModel(server: chosen, firstStart: firstStart, pages: { server.pages(on: $0) }, log: log, phrases: language.phrasebook)
    }

    /// A word that was proved has paired this Mac, the server's first
    /// device. **What is kept of the server is kept at once**: a server
    /// pairs one device by its word, and an app that ended before the
    /// password was chosen would have lost it. Its pages then begin where
    /// its owner is made.
    func began(_ joined: FirstStartModel.Joined) {
        pagesToBeginAt = joined.pages
        session.connect(joined.link)
    }

    /// The page of the server's own pages; nil where there is no way to
    /// them. `openOutside` hands an address that is no page of the
    /// server's to the system's own browser.
    ///
    /// The pages a first start left begin where the server's owner is
    /// made, once: the first page's address carries the server's word,
    /// and is handed to the one page that shows it and held nowhere after.
    func serverPagesModel(openOutside: @escaping @MainActor (URL) -> Void) -> ServerPagesModel? {
        let begun = pagesToBeginAt
        pagesToBeginAt = nil
        guard let link = session.link, let managed = managedServer else { return nil }
        let pages = begun.flatMap { $0.store == managed.store ? $0 : nil } ?? managed
        let session = session
        return ServerPagesModel(pages: pages, phrases: language.phrasebook.settings,
                                overTheOwnersPage: language.phrasebook.setup.passwordManagersWay, log: log,
                                shows: { key, shown in HeldKey(key)?.isShown(by: shown) ?? false },
                                anotherAnswers: { session.anotherAnswers(on: link) }, openOutside: openOutside)
    }

    /// The store of what the pages of the server this Mac is paired with
    /// keep here: of the one it is connected to, and of the one another
    /// answers for meanwhile, of which nothing is forgotten. Every other
    /// store is taken away (`PagesStores`).
    var pagesStore: UUID? {
        (session.link ?? session.strange).flatMap { server.pages(on: $0) }?.store
    }

    /// What the pages of a server that is this Mac's no longer kept here
    /// is taken away.
    ///
    /// **A run apart takes nothing away**: the stores are the app's, not
    /// a run's, and those of the app as it is used are not a spec's to
    /// touch. What a run apart left goes at the app's own next start.
    func keepOnlyThePagesOfThisServer() async {
        guard ThisApp.apart == nil else { return }
        await PagesStores.keepOnly(pagesStore, log: log)
    }

    /// The page of a server that no longer takes this Mac, or at whose
    /// address another answers; nil where this build's kind of server
    /// has none, and is joined as any other.
    func partedPage(_ link: ServerLink, another: Bool) -> AnyView? {
        joining.parted?(link, another)
    }

    /// What is kept for whoever watches, under the name and in the
    /// language it was made for, is made anew for another.
    private func keepForWhoeverWatches() {
        let viewer = [profiles.current.id, profiles.viewerName, language.language.rawValue]
        guard browseIsFor != viewer else { return }
        browse = [:]
        search = nil
        browseIsFor = viewer
    }

    func searchModel() -> SearchModel {
        keepForWhoeverWatches()
        if let search { return search }
        let made = SearchModel(catalogue: catalogue, list: myList, history: history, log: log,
                               phrases: language.phrasebook)
        search = made
        return made
    }

    /// The page of the whole list of whoever is watching.
    func myListModel() -> MyListModel {
        MyListModel(list: myList, kept: profiles.listArrangement, log: log, viewer: profiles.viewerName,
                    phrases: language.phrasebook)
    }

    /// The page that adds a profile, or changes one.
    func profileEditModel(_ purpose: ProfileEditModel.Purpose) -> ProfileEditModel {
        ProfileEditModel(purpose: purpose, profiles: profiles, phrases: language.phrasebook)
    }

    /// What whoever is watching reads and how it looks, away from a play.
    func subtitleStyleModel() -> SubtitleStyleModel {
        SubtitleStyleModel(store: subtitleLook, language: subtitleLanguage, log: log,
                           viewer: profiles.viewerName, phrases: language.phrasebook)
    }

    /// Whether intros are gone past by themselves for whoever is watching.
    func introSkippingModel() -> IntroSkippingModel {
        IntroSkippingModel(store: introSkipping, log: log, viewer: profiles.viewerName, phrases: language.phrasebook)
    }

    /// What whoever is watching shares with Trakt, as the settings show it.
    func sharingModel() -> SharingModel {
        SharingModel(keep: profiles.sharing, service: sharingService, log: log, viewer: profiles.current.name,
                     phrases: language.phrasebook,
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
    /// taken into this Mac's history, where their profile is signed in
    /// and something changed there. True: the history changed, and the
    /// home page's rows are to be read again.
    @discardableResult
    func bringFromElsewhere(anyway: Bool = false) async -> Bool {
        guard let sharing else { return false }
        let changed = await sharing.elsewhere.look(anyway: anyway).changedTheHistory
        if changed, anyway, let home = browse[.home] { await home.refreshContinuing() }
        return changed
    }

    /// Everything this Mac remembers of what the profile that is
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

    /// The history of its people's plays, as the server the library was
    /// last opened on keeps it; nil where that server keeps none, and
    /// before the library was opened.
    private var played: (any HistoryKeeping)? { joined.flatMap { server.history(on: $0) } }

    /// Whether there is a page of the plays to open.
    var keepsAHistory: Bool { played != nil }

    /// The page of the plays of whoever is watching; nil where the server
    /// keeps none.
    func historyModel() -> HistoryModel? {
        played.map {
            HistoryModel(keeping: $0, profile: profiles.current.id, catalogue: catalogue, log: log, viewer: profiles.viewerName,
                         phrases: language.phrasebook)
        }
    }

    /// The page of what whoever is watching has finished.
    func watchedModel() -> WatchedModel {
        WatchedModel(history: history, next: next, log: log, viewer: profiles.viewerName,
                     phrases: language.phrasebook)
    }

    /// Where the films of whoever is watching stand on their other
    /// devices is taken into this Mac's history, where the server keeps
    /// it: what was left there goes on here at its minute. `anyway`: the
    /// library was opened, a play ended or the app is in front again;
    /// else no more often than once a minute. True: the history changed,
    /// and the rows that show it are to be read again.
    @discardableResult
    func lookAtWhereFilmsStand(anyway: Bool = false) async -> Bool {
        guard let together else { return false }
        return await together.look(anyway: anyway).changedTheHistory
    }

    /// What whoever is watching put on their list, took off it and chose
    /// on their other devices is taken into this Mac's own, where the
    /// server keeps it. `anyway`: the library was opened or the app is in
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
    /// the server the library was last opened on keeps any: a profile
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
        keepForWhoeverWatches()
        if let model = browse[page] { return model }
        let model = BrowseModel(page: page, catalogue: catalogue,
                                related: server.related(on: link), serversRows: server.rows(on: link),
                                history: history, list: myList, next: next, missing: missing,
                                log: log, viewer: profiles.viewerName, phrases: language.phrasebook)
        browse[page] = model
        return model
    }

    /// What a title's page knows of it: here, which film or episode a
    /// press of Play means.
    func titleModel(for title: Title, on link: ServerLink) -> TitleModel {
        TitleModel(title: title, catalogue: catalogue, history: history, list: myList,
                   missing: missing, related: server.related(on: link), next: next, log: log, phrases: language.phrasebook)
    }

    func launchModel(for intent: PlayIntent, on link: ServerLink) -> LaunchModel {
        LaunchModel(intent: intent, source: server.streams(on: link), history: history, log: log,
                    phrases: language.phrasebook)
    }

    /// Every version the server has of a film or an episode, for whoever
    /// wants to choose.
    func streamsModel(for playable: Playable, on link: ServerLink) -> StreamsModel {
        StreamsModel(playable: playable, source: server.streams(on: link), log: log, phrases: language.phrasebook)
    }

    /// One play: its screen model, and what its engine draws into.
    func player(for request: PlaybackRequest, on link: ServerLink) -> PlayerParts {
        let engine = MPVEngine(userAgent: ThisApp.userAgent, shelf: shelf, places: places, tuning: tuning)
        let model = PlayerModel(request: request, engine: engine, host: SystemPlaybackHost(), display: NoDisplay(),
                                pictures: pictures, history: history,
                                choices: trackChoices, looks: subtitleLook, sounds: sounds,
                                reads: subtitleLanguage.language(),
                                skipsIntrosByThemselves: introSkipping.skipsByItself(), catalogue: catalogue,
                                source: server.streams(on: link), tap: server.tap(on: link),
                                skips: server.skips(on: link), sitting: sitting,
                                related: server.related(on: link), elsewhere: PlayTellings([sharing?.plays, together?.plays]),
                                next: next,
                                log: log, phrases: language.phrasebook)
        return PlayerParts(request: request, model: model, surface: engine.surface)
    }
}
