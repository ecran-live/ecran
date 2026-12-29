import Domain
import Foundation
import Observation
import Phrasebook

/// A title's page: what it is, what its one big button would play,
/// whether it is on the list of whoever is watching, and for a series
/// the season being looked at with what was watched of it. Of a title
/// that has nothing to play yet the big button is "Tell me when it is
/// here", and the page says whether it is waited for.
///
/// **Where the server says what a title's Play means, the button is its
/// answer** (`NextTogether`): which episode, from where, and why. A
/// series' page is drawn once the server said it, as it waits for the
/// catalogue; a film's button stands as this device's own place has it
/// until the server has said, and as the server said last from then on.
/// A server that says none of it leaves the button to the app's rules.
@MainActor
@Observable
public final class TitleModel {
    /// What the page's main button plays.
    public struct NextUp: Equatable, Sendable {
        /// Nil for a film.
        public let episode: Episode?
        /// Where it goes on from; nil: its beginning.
        public let resumeAt: Double?
        public let secondsLeft: Double?
        /// How much of it has played, 0 to 1.
        public let fraction: Double
        /// The series was watched to its end: this is its first episode
        /// again. Of a film, where the server says what Play means: it
        /// was watched to its end, and plays again.
        public let again: Bool
    }

    /// What the page was opened with; `detail` replaces it once loaded.
    public let title: Title
    public private(set) var state: Loadable<TitleDetail> = .idle
    public private(set) var seasons: [Season] = []
    /// A season's number, not its place in the list.
    public private(set) var selectedSeason: Int?
    public private(set) var nextUp: NextUp?
    /// Per episode (`Episode.id`), how much of it has played: 1 is watched.
    public private(set) var marks: [String: Double] = [:]
    /// On "My List".
    public private(set) var isOnMyList: Bool
    /// The title has nothing to play yet: the server said so, or
    /// somebody on this Apple TV still waits for it. The page then
    /// offers to tell when it is here, in Play's place.
    public private(set) var notHere = false
    /// Whoever is watching asked to be told when it is here.
    public private(set) var isWaitedFor = false
    /// The rows under the buttons: the film's collection, then titles
    /// like it. Empty until the server has answered,
    /// and where it knows of none. Set once: a row is not changed
    /// while the page is open.
    public private(set) var rows: [TitleRow] = []
    /// Whether it is known which rows the page has: the server has
    /// answered, or will not be asked. What stands under the rows (a
    /// film's facts) is drawn from then on, so that it is not drawn
    /// and then pushed down.
    public private(set) var rowsSettled: Bool
    /// Which of the rows' titles have nothing to play yet.
    public private(set) var rowsNotHere: Set<String> = []
    /// Which of the collection's films whoever is watching saw to the end.
    public private(set) var watchedFilms: Set<String> = []
    /// The film of the collection that comes next for them (`NextFilm`).
    public private(set) var nextFilm: String?
    /// The card of a row that has the focus: the page's top says its
    /// title in the page's own place (`face`). Nil while the focus is
    /// on anything of the page's own.
    public private(set) var previewed: Title?

    private let catalogue: any Catalogue
    private let history: any WatchHistory
    private let list: any MyList
    private let waitList: (any WaitList)?
    private let missing: MissingTitles?
    private let trailers: (any TrailerSource)?
    private let related: (any RelatedSource)?
    private let next: NextTogether?
    private let log: any EventLog
    private let phrases: Phrasebook
    /// What the server has said of what the button plays: nothing yet;
    /// its word; or that it says none of it, of a title its catalogue
    /// and its own folders hold nothing of.
    private enum Says { case notYet, theServer, none }

    @ObservationIgnored private var says: Says
    /// The asking of the server what Play means (the tests wait on it).
    @ObservationIgnored private(set) var asking: Task<Void, Never>?
    /// The trailer the server was told about, and the telling (the tests wait on it).
    @ObservationIgnored private var preparedTrailer: String?
    @ObservationIgnored private(set) var preparing: Task<Void, Never>?
    /// The asking for the rows (the tests wait on it).
    @ObservationIgnored private(set) var relating: Task<Void, Never>?

    /// `trailers`: where a title's trailer is had from; nil: the page
    /// offers none. `waitList`: what whoever is watching asked to be
    /// told of, and `missing`: what the server said has nothing to
    /// play; with neither, every title's page offers to play it.
    /// `related`: where the titles the page leads to are had from;
    /// nil: the page has no rows of them. `next`: what a press does, as
    /// the server says it; nil where the server says none of it at all.
    public init(title: Title, catalogue: any Catalogue, history: any WatchHistory, list: any MyList,
                waitList: (any WaitList)? = nil, missing: MissingTitles? = nil,
                trailers: (any TrailerSource)? = nil, related: (any RelatedSource)? = nil,
                next: NextTogether? = nil,
                log: any EventLog, phrases: Phrasebook = .english) {
        self.phrases = phrases
        self.title = title
        self.trailers = trailers
        self.related = related
        self.next = next
        says = .notYet
        rowsSettled = related == nil
        self.catalogue = catalogue
        self.history = history
        self.list = list
        self.waitList = waitList
        self.missing = missing
        self.log = log
        isOnMyList = list.contains(title.id)
        refreshWaiting()
        // A film's button is known before the catalogue answers.
        if title.kind == .film { refreshProgress() }
    }

    public var detail: TitleDetail? { state.value }

    /// The title as the catalogue has it once loaded: the one to play with.
    public var known: Title { detail?.title ?? title }

    /// The name to show: the catalogue's once it is known.
    public var name: String { known.name }

    public var season: Season? {
        seasons.first { $0.number == selectedSeason }
    }

    // MARK: loading

    /// Loads once; the page coming back into view does not ask again.
    public func loadIfNeeded() async {
        guard state.isIdle else { return }
        // Somebody waited for it and it came: its page is open, so
        // they have been told, and it leaves the home page's row.
        if waitList?.arrived().contains(where: { $0.id == title.id }) == true {
            waitList?.seen(title.id)
            log.note("title \(title.id): it came and its page was opened")
        }
        // A card of a row names its trailer: the server starts on it
        // while the catalogue is still asked for the rest.
        prepareTrailer()
        // What the page leads to is asked of the server beside the
        // catalogue: neither waits for the other.
        relating = Task { await loadRows() }
        await load()
    }

    /// The page is open: its trailer is about to be wanted, and the
    /// server is told so once, so that "Trailer" finds the file there.
    /// Not waited for.
    private func prepareTrailer() {
        guard let trailers, let id = known.trailer, id != preparedTrailer, trailers.trailer(of: known) != nil else { return }
        preparedTrailer = id
        log.note("title \(title.id): its trailer asked to be made ready")
        let known = known
        preparing = Task { await trailers.prepare([known], soon: true) }
    }

    public func load() async {
        state = .loading
        var exact: String?
        guard let outcome = await Loadable.outcome(in: phrases.failures, exactly: { exact = $0 },
                                                   of: { try await catalogue.detail(of: title) }) else {
            state = .idle
            return
        }
        // What a series' Play means is the server's to say, where it
        // says: asked before the page is drawn, which opens on the
        // season that is being watched.
        var said: Said<NextPlay?>?
        if case .loaded = outcome, title.kind == .series, let next { said = await next.next(of: title) }
        state = outcome
        switch outcome {
        case .loaded(let detail):
            seasons = detail.seasons
            // A film's button was asked for as this model was made.
            if let said { take(said) }
            readProgress()
            // A title this Apple TV kept names its trailer only now.
            prepareTrailer()
            // The season being watched; else the first season proper; a
            // series of specials only still opens on something.
            if season == nil { selectedSeason = nextUp?.episode?.season ?? seasons.first?.number }
            log.note(Self.summary(of: detail, seasons: seasons))
        case .failed(let why):
            log.note("title \(title.id) failed: \(exact ?? why)")
        case .idle, .loading:
            break
        }
    }

    public func select(season number: Int) {
        guard seasons.contains(where: { $0.number == number }) else { return }
        selectedSeason = number
    }

    // MARK: what was watched

    /// Reads the history and the list again: at every return to the
    /// page, since a play may have moved the one and another page the
    /// other. Where the server says what Play means, it is asked again.
    public func refreshProgress() {
        readProgress()
        askWhatPlays()
    }

    /// What this device has of the title: whether it is on the list,
    /// how much of each episode has played, and, where the server does
    /// not say it, what the button plays.
    private func readProgress() {
        isOnMyList = list.contains(title.id)
        refreshWaiting()
        refreshRowMarks()
        switch title.kind {
        case .film:
            // The server's word for the button stands once it was said.
            guard says != .theServer else { return }
            let entry = history.entry(of: .film(titleID: title.id))
            nextUp = NextUp(episode: nil, resumeAt: entry?.resumePosition, secondsLeft: entry?.resumePosition == nil ? nil : entry?.secondsLeft,
                            fraction: entry?.resumePosition == nil ? 0 : entry?.fraction ?? 0, again: false)
        case .series:
            guard detail != nil else { return }
            let played = history.entries().filter { $0.title?.id == title.id || $0.playable.seriesID == title.id }
            marks = Dictionary(played.compactMap { entry in entry.playable.episodeID.map { ($0, entry.fraction) } },
                               uniquingKeysWith: { first, _ in first })
            // Which episode plays is the server's to say, and nothing
            // is worked out here.
        }
    }

    /// Asks the server what the button plays, behind whatever asking is
    /// under way: a film at once, a series once the catalogue said which
    /// episodes it has.
    private func askWhatPlays() {
        guard let next, title.kind == .film || detail != nil else { return }
        let before = asking
        asking = Task { [weak self, title] in
            await before?.value
            guard !Task.isCancelled else { return }
            let said = await next.next(of: title)
            guard !Task.isCancelled, let self else { return }
            self.take(said)
        }
    }

    /// What the server answered: its word is the button's; where it says
    /// none of it a series has no button, and its page says why
    /// (`noCatalogue`), while a film goes on by this device's own place;
    /// and where it could not be asked, the button stands as it is.
    private func take(_ said: Said<NextPlay?>) {
        switch said {
        case .said(let play):
            says = .theServer
            let up = Self.nextUp(said: play, in: detail, of: title)
            if nextUp != up { nextUp = up }
        case .saysNone:
            says = .none
            if title.kind == .series, nextUp != nil { nextUp = nil }
        case .notNow:
            break
        }
    }

    /// The button as the server says it. A film that was watched to its
    /// end plays again, and says so under its button as a series does.
    private static func nextUp(said play: NextPlay?, in detail: TitleDetail?, of title: Title) -> NextUp? {
        guard let play else { return nil }
        let episode = play.episode.map { said in
            detail?.episodes.first { $0.season == said.season && $0.number == said.number }
                ?? Episode(seriesID: title.id, season: said.season, number: said.number)
        }
        switch play.why {
        case .left(let position, let duration):
            return NextUp(episode: episode, resumeAt: position, secondsLeft: max(0, duration - position),
                          fraction: min(1, max(0, position / duration)), again: false)
        case .next, .first:
            return NextUp(episode: episode, resumeAt: nil, secondsLeft: nil, fraction: 0, again: false)
        case .again:
            return NextUp(episode: episode, resumeAt: nil, secondsLeft: nil, fraction: 0, again: true)
        }
    }

    // MARK: the titles it leads to

    /// Asks the server once what the title leads to. The rows come
    /// while the focus is on the page's buttons, and stay as they came.
    private func loadRows() async {
        guard let related, rows.isEmpty else { return }
        defer { rowsSettled = true }
        do {
            guard let found = try await related.related(to: title) else {
                log.note("title \(title.id): the server knows nothing it leads to")
                return
            }
            missing?.note(found)
            rowsNotHere = found.notHere
            rows = TitleRows.rows(of: found, in: phrases.title)
            refreshRowMarks()
            let toCome = found.notHere.count
            log.note("title \(title.id): leads to "
                + (found.collection.map { "\($0.films.count) of \"\($0.name)\" and " } ?? "")
                + "\(found.similar.count) like it" + (toCome > 0 ? ", \(toCome) not here yet" : ""))
        } catch is CancellationError {
            return
        } catch {
            log.note("title \(title.id): what it leads to was not had: \((error as? Failure)?.message ?? "\(error)")")
        }
    }

    /// Whether a title of the rows has nothing to play yet: the server
    /// said so with the rows, and has not said since that it came.
    public func isNotHere(_ other: Title) -> Bool {
        rowsNotHere.contains(other.id) && missing?.hasCome(other.id) != true
    }

    /// What a poster of a row says across its foot: in the collection,
    /// which film this page is of, which comes next, and which were
    /// watched.
    public func mark(on other: Title, in row: TitleRow) -> TitleRow.Mark? {
        guard row.kind == .collection else { return nil }
        if other.id == title.id { return .thisOne }
        if other.id == nextFilm { return .next }
        return watchedFilms.contains(other.id) ? .watched : nil
    }

    /// What stands under a poster of a row: in the collection, the
    /// year the film came out, the films standing in that order, from
    /// left to right.
    public func caption(of other: Title, in row: TitleRow) -> String? {
        row.kind == .collection ? other.year : nil
    }

    /// The film whose page this is stands in its collection's row to
    /// be seen there, not to be opened: its page is this one.
    public func opens(_ other: Title) -> Bool {
        other.id != title.id
    }

    // MARK: what the page's top shows

    /// What the page's top says and pictures: its own title, or the
    /// title of the row's card that has the focus.
    public var face: TitleFace {
        if let previewed { return .card(previewed, notHere: isNotHere(previewed)) }
        return .own(known, detail: detail)
    }

    /// The title whose trailer the page's large picture may play: the
    /// card's under the focus. The page's own has its "Trailer" button,
    /// and nothing plays behind it.
    public var trailerTitle: Title? { previewed }

    /// A card of a row took the focus: the page's top is its title's.
    /// The page's own film, which its collection's row shows and does
    /// not open, is the page's own there too.
    public func focus(onCard card: Title) {
        let next = opens(card) ? card : nil
        if previewed != next { previewed = next }
    }

    /// The focus is on something of the page's own title (a button, a
    /// season, an episode, the film's facts): the top is its own again.
    public func focusOnThePagesOwn() {
        if previewed != nil { previewed = nil }
    }

    private func refreshRowMarks() {
        let films = rows.first { $0.kind == .collection }?.titles ?? []
        let finished = NextFilm.finished(of: films, in: history)
        watchedFilms = Set(finished.keys)
        nextFilm = NextFilm.next(in: films, finished: finished)?.id
    }

    // MARK: a title that is not here yet

    private func refreshWaiting() {
        isWaitedFor = waitList?.isWaiting(for: title.id) ?? false
        notHere = isWaitedFor || missing?.contains(title.id) == true
    }

    /// Whether the page can offer to tell: not where nothing keeps
    /// what is waited for, nor before it knows what the title is called.
    public var canWait: Bool { waitList != nil && (isWaitedFor || !known.name.isEmpty) }

    /// The main button of a title that is not here: "Tell me when it
    /// is here", and once pressed "You will be told".
    public var waitLabel: String {
        isWaitedFor ? phrases.title.youWillBeTold : phrases.title.tellMeWhenItIsHere
    }

    /// That button, pressed: the title is waited for, or the asking is
    /// taken back. It is kept as the catalogue has it by then, with
    /// its pictures, for the row it comes into when it is here.
    public func toggleWaiting() {
        guard let waitList, canWait else { return }
        if isWaitedFor {
            waitList.stopWaiting(for: title.id)
        } else {
            waitList.wait(for: known)
        }
        refreshWaiting()
        log.note("title \(title.id): \(isWaitedFor ? "waited for" : "no longer waited for") (\(waitList.waiting().count) waited for)")
    }

    // MARK: the button

    /// Of a series the server says nothing of (it has no catalogue, and
    /// its own folders hold no file of the series): why the page lists
    /// no episode and plays none, in one sentence that says what the
    /// server's owner does about it. Nil for any other title.
    public var noCatalogue: String? {
        says == .none && title.kind == .series ? phrases.failures.noCatalogueYet : nil
    }

    /// "Play", "Resume", "Play S1 · E1", "Resume S10 · E2".
    public var playLabel: String {
        phrases.title.play(resuming: nextUp?.resumeAt != nil, place: nextUp?.episode?.place)
    }

    /// Under the button: "19 min left", "From the beginning again";
    /// of a title that is not here, that it is not; of a series the
    /// server says nothing of, why it plays none (`noCatalogue`).
    public var playDetail: String? {
        if notHere { return isWaitedFor ? phrases.title.notHereYetYouWillBeTold : phrases.title.notHereYet }
        if let noCatalogue { return noCatalogue }
        if let left = nextUp?.secondsLeft, nextUp?.resumeAt != nil { return ClockText.left(left, in: phrases.player) }
        return nextUp?.again == true ? phrases.title.watchedItAll : nil
    }

    /// Whether the button has anything to play: not while a series'
    /// episodes are unknown.
    public var canPlay: Bool { playable != nil }

    /// What the main button plays.
    public var playable: Playable? {
        switch title.kind {
        case .film: return .film(titleID: title.id)
        case .series: return nextUp?.episode?.playable
        }
    }

    /// The main button's play. Which version it plays is found out then,
    /// not before: a list of versions costs the server a search and a
    /// download it starts on the spot (README), too much for a page that
    /// is only being looked at.
    public func intent(fromStart: Bool = false) -> PlayIntent? {
        guard playable != nil else { return nil }
        return PlayIntent(title: known, episode: nextUp?.episode, fromStart: fromStart)
    }

    /// One episode, chosen in the list.
    public func intent(for episode: Episode) -> PlayIntent {
        PlayIntent(title: known, episode: episode)
    }

    /// The main button's play, asked for where the page is not open (a
    /// poster's menu, a page's large picture): found the way the page
    /// finds it, a film itself and of a series the episode that is next
    /// for whoever watches. Nil where there is nothing to play.
    public func intentOnceKnown() async -> PlayIntent? {
        await learn()
        return intent()
    }

    /// The page's own knowledge, as a press that does not open it needs
    /// it: the catalogue's answer, and the server's word for which
    /// episode plays where the server says it, each asked for once. A
    /// page that has its answers already asks the server again, and
    /// waits for its word.
    private func learn() async {
        guard state.isIdle else {
            refreshProgress()
            await asking?.value
            return
        }
        await loadIfNeeded()
    }

    /// The versions to list for the same press: those of what the main
    /// button would play.
    public func versionsOnceKnown() async -> VersionsOf? {
        await learn()
        guard canPlay else { return nil }
        return VersionsOf(title: known, episode: nextUp?.episode)
    }

    // MARK: what it is, and its trailer

    /// A film's page: what the catalogue knows of it, each under a
    /// heading. Empty for a series (its page has `credits`), and until
    /// the catalogue has answered.
    public var facts: [TitleFact] {
        guard title.kind == .film, let detail else { return [] }
        return TitleFacts.list(of: detail, in: phrases)
    }

    /// A series' page: who is in it, who wrote it and where it is
    /// from, in one line. Nil for a film, whose `facts` say more.
    public var credits: String? {
        guard title.kind == .series, let detail else { return nil }
        return TitleFacts.line(of: detail, in: phrases.title)
    }

    /// The title's trailer, for the page's "Trailer" button: nil where
    /// the catalogue names none (the button is not drawn). A title that
    /// was kept without it has it once the catalogue has answered.
    public var trailer: Trailer? {
        trailers?.trailer(of: known)
    }

    /// The "Trailer" button, pressed: the trailer to play, with its
    /// sound, over the whole screen.
    public func openTrailer() -> Trailer? {
        guard let trailer else { return nil }
        log.note("title \(title.id): trailer opened")
        return trailer
    }

    // MARK: the list

    /// Whether the page can put the title on the list: not before it
    /// knows what the title is called (a page opened by its id alone).
    public var canList: Bool { isOnMyList || !known.name.isEmpty }

    /// Puts the title on "My List", or takes it off. It is kept as the
    /// catalogue has it by then, with its pictures.
    public func toggleMyList() {
        if isOnMyList {
            list.remove(title.id)
        } else {
            guard canList else { return }
            list.add(known)
        }
        isOnMyList = list.contains(title.id)
        log.note("title \(title.id): \(isOnMyList ? "put on My List" : "taken off My List") (\(list.titles().count) on it)")
    }

    private static func summary(of detail: TitleDetail, seasons: [Season]) -> String {
        let head = "title \(detail.title.id) \"\(detail.title.name)\""
        switch detail.title.kind {
        case .film:
            return "\(head): a film"
        case .series:
            let proper = seasons.filter { !$0.isSpecials }
            let specials = seasons.first(where: \.isSpecials)?.episodes.count ?? 0
            return "\(head): \(proper.count) seasons, \(proper.reduce(0) { $0 + $1.episodes.count }) episodes"
                + (specials > 0 ? ", \(specials) specials" : "")
        }
    }
}

private extension Playable {
    var seriesID: String? {
        if case .episode(let seriesID, _, _) = self { return seriesID }
        return nil
    }

    /// `Episode.id` of the episode this plays.
    var episodeID: String? {
        if case .episode(_, let season, let number) = self { return "\(season):\(number)" }
        return nil
    }
}
