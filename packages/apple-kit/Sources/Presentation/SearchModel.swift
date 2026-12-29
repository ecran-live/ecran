import Domain
import Observation
import Phrasebook

/// The search screen: what is typed, the names offered to pick (before
/// anything is typed too), and what the catalogue found for it.
///
/// A search goes out once the typing has rested for `rest`, and is then
/// left to finish: at a remote's pace a letter comes about as often as
/// an answer, and an answer thrown away at every letter shows nothing
/// until the typing stops. So an answer to fewer letters than are typed
/// now is shown while the newest search is on its way, as long as it
/// found something and its letters still begin what is typed. An older
/// answer never takes the place of a newer one, and nothing lands once
/// the field is cleared.
///
/// A name that was picked is asked for at once, and the focus is led
/// to the poster of the title that was picked, or to the first one
/// found for it (`picksFound`, `pickedCard`); the line of names stays
/// as it is while one of them has the focus (`nameFocus`).
///
/// What was found can be put on "My List" from here, and what is on it
/// is marked.
@MainActor
@Observable
public final class SearchModel {
    public private(set) var query = ""
    public private(set) var state: Loadable<SearchResults> = .idle
    /// The search failed because the server has no catalogue to ask.
    private var hasNoCatalogue = false
    /// What a failed search failed of, over its reason: that the server
    /// has no catalogue, or that the search did not work.
    public var failureHeadline: String { hasNoCatalogue ? phrases.failures.noCatalogue : phrases.search.didNotWork }
    /// The letters that what is on the screen was found for: fewer than
    /// are typed, while the newest search is on its way.
    public private(set) var foundFor: String?
    /// A search is on its way while older results may still be showing.
    public private(set) var isSearching = false
    /// Which titles are on the list of whoever is watching.
    public private(set) var listedIDs: Set<String> = []

    /// Shorter than this, a query is not sent.
    public nonisolated static let shortestQuery = 2

    private let catalogue: any Catalogue
    private let list: any MyList
    private let history: any WatchHistory
    private let log: any EventLog
    private let rest: Duration
    /// What the Apple TV knows of whoever is watching: their list, then
    /// what they watched.
    private var own: [Title] = []
    /// The name last picked from the line while it was shown short.
    private var pickedShort: SearchName?
    /// The typing's rest before a search goes out: a newer keystroke
    /// ends it.
    private var resting: Task<Void, Never>?
    /// The searches that are out, by their number. None is called back.
    private var sent: [Int: Task<Void, Never>] = [:]
    /// The number of the newest query, and of the newest one whose
    /// answer may no longer be replaced by an older one.
    private var asked = 0
    private var landed = 0
    /// The line of names as it stood when one of them took the focus;
    /// nil while none has it.
    private var held: [SearchName]?
    /// The number of the search a pick asked for, while its answer is
    /// on its way and nothing else was typed.
    private var pickAsked: Int?
    /// The name that pick typed.
    private var pickedName: String?

    private let phrases: Phrasebook
    /// The last failure's own sentence, in English, for the log.
    private var exact: String?

    public init(catalogue: any Catalogue, list: any MyList, history: any WatchHistory, log: any EventLog,
                phrases: Phrasebook = .english, rest: Duration = .milliseconds(150)) {
        self.phrases = phrases
        self.catalogue = catalogue
        self.list = list
        self.history = history
        self.log = log
        self.rest = rest
    }

    // MARK: the names

    /// The names to pick: before anything is typed the ones of whoever
    /// is watching, then the ones that fit what is typed, theirs first.
    /// Picking one types it.
    public var names: [String] {
        SearchNames.offered(for: query, own: own, found: state.value)
    }

    /// The same names with what the line shows for each: a long one is
    /// shown short, so that more than two fit. While one of them has
    /// the focus, the line as it stood when the focus came to it.
    public var offers: [SearchName] {
        held ?? SearchNames.shown(names)
    }

    // MARK: the list

    /// The list and what was watched, read: when the page appears and
    /// at every return to it, since a title's page or a play may have
    /// changed them.
    public func refreshListed() {
        let listed = list.titles()
        let ids = Set(listed.map(\.id))
        if ids != listedIDs { listedIDs = ids }
        let known = listed + history.entries().compactMap(\.title)
        if known != own { own = known }
    }

    public func isOnMyList(_ title: Title) -> Bool {
        listedIDs.contains(title.id)
    }

    /// Puts a title that was found on the list, or takes it off: what
    /// holding its poster offers.
    public func toggleMyList(_ title: Title) {
        if isOnMyList(title) {
            list.remove(title.id)
            log.note("search: \(title.id) taken off My List")
        } else {
            list.add(title)
            log.note("search: \(title.id) put on My List")
        }
        refreshListed()
    }

    // MARK: the focus

    /// How many picks were answered with a poster while a name still
    /// had the focus. At each, the page moves the focus to
    /// `pickedCard`: whoever picked a name wants its title, and the
    /// posters are where it is.
    public private(set) var picksFound = 0

    /// Where the focus goes at the last such answer: the poster of the
    /// very title that was picked, in whichever row it is, and the
    /// first poster where none is (a film picked by its name once had
    /// the focus on a series whose name begins with the film's, the
    /// film one row down).
    public private(set) var pickedCard: BrowseCard?

    /// A row's posters that the screen shows beside the keys without
    /// the row being moved along: one further along is not drawn yet
    /// and cannot take the focus.
    static let postersOnScreen = 4

    /// The poster of the title a picked name is of: the viewer's own
    /// title by that name where it is among what was found (a series
    /// and a film may share a name), or else the one whose name is the
    /// picked one, letter for letter once capitals, accents and
    /// punctuation are put aside. Nothing near enough counts.
    private func card(of name: String, in found: SearchResults) -> BrowseCard? {
        let shown = found.series.prefix(Self.postersOnScreen).map { (BrowseCard.Row.found(.series), $0) }
            + found.films.prefix(Self.postersOnScreen).map { (BrowseCard.Row.found(.film), $0) }
        let ownID = own.first { $0.name == name }?.id
        let plain = SearchNames.plain(name)
        let hit = shown.first { $0.1.id == ownID } ?? shown.first { SearchNames.plain($0.1.name) == plain }
        return hit.map { BrowseCard(row: $0.0, titleID: $0.1.id) }
    }

    /// A name to pick has the focus, or none has any more: the page's
    /// word, the app's own keyboard's only (the Apple TV's draws its
    /// names itself). While one has it the line is not changed under
    /// it: a name that is picked is typed, and what is typed is no
    /// longer offered, so the name left the line under the focus, which
    /// then fell to the screen's first key (found on the TV).
    /// The line is brought up to what is typed when the
    /// focus leaves it.
    public func nameFocus(_ has: Bool) {
        guard has != (held != nil) else { return }
        held = has ? SearchNames.shown(names) : nil
    }

    /// Where the remote lands when it comes from the keyboard (down
    /// from the Apple TV's own, right from the app's): the first poster
    /// of the first row, whichever key it left from. Nil while nothing
    /// was found.
    public var firstCard: BrowseCard? {
        guard let found = state.value else { return nil }
        if let first = found.series.first { return BrowseCard(row: .found(.series), titleID: first.id) }
        return found.films.first.map { BrowseCard(row: .found(.film), titleID: $0.id) }
    }

    // MARK: the search

    /// What the system's field holds now. A name that was picked
    /// arrives the way the line showed it, since that is what the
    /// system types: one that was shown short is taken for the whole of
    /// it.
    public func setQuery(_ typed: String) {
        let text = whole(typed)
        take(text, picked: names.contains(text))
    }

    /// A key of the app's own keyboard was pressed.
    public func press(_ key: SearchKey) {
        take(SearchKeys.typed(key, onto: query), picked: false)
    }

    /// A name was picked from the ones offered beside the app's own
    /// keyboard: it is typed whole, however short it was shown.
    public func pick(_ name: String) {
        take(name, picked: true)
    }

    private func take(_ text: String, picked: Bool) {
        guard text != query else { return }
        let before = Self.letters(of: query)
        if picked {
            let offeredFor = before.isEmpty ? "before anything was typed" : "for \"\(before)\""
            log.note("search: \"\(text)\" picked from the names offered \(offeredFor)")
        }
        query = text
        let term = Self.letters(of: text)
        // A space after the letters asks nothing new.
        guard term != before else { return }
        // A pick is not typing: no letter follows it to rest for.
        ask(term, atOnce: picked)
        pickAsked = picked ? asked : nil
        pickedName = picked ? text : nil
    }

    /// The name that a text stands for: itself, unless it is a name
    /// the line shows short. The system says a pick more than once, the
    /// later times when the line no longer offers it, so the last one
    /// is remembered until something else is typed.
    private func whole(_ typed: String) -> String {
        if let pickedShort, pickedShort.shown == typed { return pickedShort.name }
        pickedShort = offers.first { $0.shown == typed && $0.shown != $0.name }
        return pickedShort?.name ?? typed
    }

    /// The same query again, after a failure.
    public func retry() {
        ask(Self.letters(of: query))
    }

    private func ask(_ term: String, atOnce: Bool = false) {
        resting?.cancel()
        asked += 1
        guard term.count >= Self.shortestQuery else {
            resting = nil
            isSearching = false
            state = .idle
            foundFor = nil
            // Nothing that is on its way lands any more.
            landed = asked
            return
        }
        isSearching = true
        let number = asked
        guard !atOnce else {
            resting = nil
            send(term, number)
            return
        }
        resting = Task { [weak self, rest] in
            try? await Task.sleep(for: rest)
            guard !Task.isCancelled else { return }
            self?.send(term, number)
        }
    }

    /// Not called back by a newer keystroke: its answer may still be
    /// the first thing there is to show.
    private func send(_ term: String, _ number: Int) {
        sent[number] = Task { [weak self, catalogue, phrases] in
            var exact: String?
            let outcome = await Loadable.outcome(in: phrases.failures, exactly: { exact = $0 }) { try await catalogue.search(term) }
            self?.exact = exact
            self?.land(outcome, for: term, number)
        }
    }

    private func land(_ outcome: Loadable<SearchResults>?, for term: String, _ number: Int) {
        sent[number] = nil
        // Something newer is on the screen, or the field was cleared.
        guard let outcome, number > landed else { return }
        let isNewest = number == asked
        let typed = Self.letters(of: query)
        if !isNewest {
            // An answer to fewer letters than are typed now: worth
            // showing only if it found something for letters that still
            // begin what is typed.
            guard let found = outcome.value, !found.isEmpty, typed.lowercased().hasPrefix(term.lowercased()) else { return }
        }
        landed = number
        // A server with no catalogue: what its owner does about it, under
        // that it has none (`failureHeadline`).
        if case .failed(let why) = outcome, why == phrases.failures.noCatalogueYet {
            hasNoCatalogue = true
            state = .failed(phrases.failures.noCatalogueWhatToDo)
        } else {
            hasNoCatalogue = false
            state = outcome
        }
        foundFor = term
        if isNewest { isSearching = false }
        switch outcome {
        case .loaded(let found):
            let first = (found.series.first ?? found.films.first).map { "; first: \($0.name)" } ?? ""
            let meanwhile = isNewest ? "" : "; shown while \"\(typed)\" is searched"
            log.note("search \"\(term)\": \(found.series.count) series, \(found.films.count) films\(first)\(meanwhile)")
        case .failed(let why):
            log.note("search \"\(term)\" failed: \(exact ?? why)")
        case .idle, .loading:
            break
        }
        guard number == pickAsked else { return }
        pickAsked = nil
        // Only while the name still has the focus: whoever went back
        // to the keys meanwhile is left there.
        guard held != nil, let found = state.value, let first = firstCard else { return }
        let own = pickedName.flatMap { card(of: $0, in: found) }
        pickedCard = own ?? first
        picksFound += 1
        log.note("search: the focus goes from the name to \(own == nil ? "the first poster found for it" : "its title's poster")")
    }

    /// What is asked for what the field holds.
    private static func letters(of text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// For tests: the typing has rested and every search that is out
    /// has ended.
    func settled() async {
        await resting?.value
        while let task = sent.values.first { await task.value }
    }
}
