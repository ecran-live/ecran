import Domain
import Foundation
import Observation
import Phrasebook

extension ListArrangement.Order {
    /// As the page's line of choices says it.
    public func label(in myList: any MyListPhrases = Phrasebook.english.myList) -> String {
        switch self {
        case .added: return myList.newestFirst
        case .name: return myList.aToZ
        }
    }
}

extension ListArrangement.Kinds {
    public func label(in myList: any MyListPhrases = Phrasebook.english.myList) -> String {
        switch self {
        case .all: return myList.all
        case .series: return myList.series
        case .films: return myList.films
        }
    }
}

/// The page of the whole list: every title whoever is watching put
/// aside, to open or to take off. The page offers it with the one added
/// last first or by name, and one kind at a time; it opens the way it
/// was left (the first time: everything, the newest first).
@MainActor
@Observable
public final class MyListModel {
    /// In which order the page shows the list.
    public typealias Order = ListArrangement.Order
    /// Which of the list the page shows.
    public typealias Kinds = ListArrangement.Kinds

    /// "My List", or "Ana's List" where the Apple TV has more than one
    /// profile.
    public let heading: String
    /// Everything on the list, the one added last first.
    public private(set) var titles: [Title]
    /// The choices are kept for whoever is watching: the page opens
    /// next time the way it was left.
    public private(set) var order: Order
    public private(set) var kinds: Kinds

    private let list: any MyList
    private let kept: any ListArrangementStore
    private let log: any EventLog
    private let phrases: Phrasebook
    /// How many the log was last told of.
    private var said: Int?

    public init(list: any MyList, kept: any ListArrangementStore, log: any EventLog, viewer: String? = nil,
                phrases: Phrasebook = .english) {
        self.list = list
        self.kept = kept
        self.log = log
        self.phrases = phrases
        heading = viewer.map(phrases.browse.list(of:)) ?? phrases.browse.myList
        titles = list.titles()
        let left = kept.arrangement()
        order = left.order
        kinds = left.kinds
        // A kind the list no longer has both of cannot be what it shows.
        if kinds != .all, !offeredKinds.contains(kinds) { show(.all) }
    }

    // MARK: what the page shows

    /// The posters of the page: the kind that was chosen, in the order
    /// that was chosen.
    public var shown: [Title] {
        let kept: [Title]
        switch kinds {
        case .all: kept = titles
        case .series: kept = titles.filter { $0.kind == .series }
        case .films: kept = titles.filter { $0.kind == .film }
        }
        switch order {
        case .added:
            return kept
        case .name:
            // Stable: two of the same name stay as the list has them.
            return kept.enumerated().sorted { a, b in
                switch Self.shelfName(a.element.name).localizedStandardCompare(Self.shelfName(b.element.name)) {
                case .orderedAscending: return true
                case .orderedDescending: return false
                case .orderedSame: return a.offset < b.offset
                }
            }.map(\.element)
        }
    }

    /// An order is worth choosing once there is more than one title.
    public var offersOrder: Bool { titles.count > 1 }

    /// The kinds to choose from: none while the list is of one kind.
    public var offeredKinds: [Kinds] {
        let series = titles.contains { $0.kind == .series }
        let films = titles.contains { $0.kind == .film }
        return series && films ? Kinds.allCases : []
    }

    /// "12 titles: 8 series, 4 films", under the heading: of the whole
    /// list, whatever the page shows of it.
    public var summary: String {
        let series = titles.filter { $0.kind == .series }.count
        let films = titles.count - series
        let words = phrases.myList
        let parts = [series == 0 ? nil : words.series(series), films == 0 ? nil : words.films(films)].compactMap { $0 }
        switch titles.count {
        case 0: return words.nothingYet
        case 1: return parts[0]
        default: return parts.count == 1 ? parts[0] : words.titles(titles.count, parts)
        }
    }

    // MARK: what the remote does

    public func show(in order: Order) {
        guard order != self.order else { return }
        self.order = order
        kept.keep(ListArrangement(order: order, kinds: kinds))
        log.note("my list: shown \(order == .added ? "newest first" : "by name")")
    }

    public func show(_ kinds: Kinds) {
        guard kinds != self.kinds, kinds == .all || offeredKinds.contains(kinds) else { return }
        self.kinds = kinds
        kept.keep(ListArrangement(order: order, kinds: kinds))
        log.note("my list: showing \(kinds.label().lowercased())")
    }

    /// Read again: when the page appears and at every return to it,
    /// since a title's page may have changed the list.
    public func refresh() {
        let now = list.titles()
        if now != titles { titles = now }
        // The last of a kind is gone: the page shows what is left.
        if kinds != .all, !offeredKinds.contains(kinds) { show(.all) }
        if said != now.count {
            said = now.count
            let left = [order == .name ? "by name" : nil, kinds == .all ? nil : "the \(kinds.label().lowercased()) only"]
                .compactMap { $0 }.joined(separator: ", ")
            log.note("my list: \(now.count) on it" + (left.isEmpty ? "" : ", shown \(left) as it was left"))
        }
    }

    public func remove(_ title: Title) {
        list.remove(title.id)
        log.note("my list: \(title.id) taken off")
        refresh()
    }

    /// Where the focus belongs once a poster has left the page, taken
    /// off here or on its own page: the one that took its place, else
    /// the last. `before`: the posters while it was there. Nil: it is
    /// still there, or nothing is.
    public func heir(of titleID: String, leaving before: [String]) -> String? {
        let now = shown
        guard !now.contains(where: { $0.id == titleID }), let place = before.firstIndex(of: titleID),
              !now.isEmpty else { return nil }
        return now[min(place, now.count - 1)].id
    }

    /// A name as a shelf orders it: without its leading article.
    static func shelfName(_ name: String) -> String {
        for article in ["the ", "a ", "an "] where name.lowercased().hasPrefix(article) && name.count > article.count {
            return String(name.dropFirst(article.count))
        }
        return name
    }
}
