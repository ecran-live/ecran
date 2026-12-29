import Domain
import Foundation
import Observation
import Phrasebook

/// The page of the plays of whoever is watching: a line a play, by day,
/// the newest first, each with how far it went and the device it was on.
///
/// **The server keeps the list, and this device none of it**: the page
/// asks when it appears, a page of lines at a time, so that a play
/// somebody forgot on another device is not shown here. The catalogue is
/// asked what each title is: the server keeps an id, and no name.
///
/// A row opens its title's page. A row is forgotten by its own button,
/// which takes that one play out of the list on every device and leaves
/// where the film stands; "Forget all" takes every line.
@MainActor
@Observable
public final class HistoryModel {
    /// One play, as the page draws it.
    public struct Row: Identifiable, Equatable, Sendable {
        /// The server's word for the line.
        public let id: String
        public let playable: Playable
        /// What a press opens: the film, or the episode's series, as the
        /// catalogue has it; with no name where it could not be asked.
        public let title: Title
        /// The title's name, or that it could not be looked up.
        public let name: String
        /// "S2 · E5 · The name of the episode", for an episode.
        public let episode: String?
        /// "Watched", "To 31:07 of 45:00".
        public let far: String
        /// How much of it played, 0 to 1, for a line under the row.
        public let fraction: Double
        /// "21:40".
        public let hour: String
        /// "On this Mac", "On The television".
        public let device: String
        /// The row read aloud.
        public let spoken: String
    }

    /// The plays that began on one day.
    public struct Day: Identifiable, Equatable, Sendable {
        /// The day's first moment, where the device is.
        public let id: Date
        /// "Today", "Yesterday", "Saturday 26 December".
        public let heading: String
        public let rows: [Row]
    }

    public enum State: Equatable, Sendable {
        /// The server is being asked for the first lines.
        case reading
        /// What `days` holds is what the server said.
        case read
        /// It could not be asked: the sentence that says so.
        case failed(String)
    }

    /// "History", or "Ana's history" where the device has more than one
    /// profile.
    public let heading: String
    public private(set) var days: [Day] = []
    public private(set) var state: State = .reading
    /// The server has plays before the ones that show.
    public private(set) var hasMore = false
    /// It is being asked for them.
    public private(set) var isReadingMore = false
    /// Why what was asked last was not done; nil once something was.
    public private(set) var problem: String?

    /// How many titles the catalogue is asked about at once.
    static let askedAtOnce = 6

    private let keeping: any HistoryKeeping
    private let profile: String
    private let catalogue: any Catalogue
    private let log: any EventLog
    private let phrases: Phrasebook
    private let calendar: Calendar
    private let now: @MainActor () -> Date
    private var lines: [HistoryLine] = []
    private var more: String?
    /// What the catalogue said of each title, by its id; nil where it
    /// could not be asked, which is asked again at the next reading.
    private var details: [String: TitleDetail] = [:]
    /// Each reading has a number: an answer to an earlier one is dropped.
    private var reading = 0

    /// `profile`: the id the server knows the profile by.
    public init(keeping: any HistoryKeeping, profile: String, catalogue: any Catalogue, log: any EventLog, viewer: String? = nil,
                phrases: Phrasebook = .english, calendar: Calendar = .current, now: @escaping @MainActor () -> Date = { Date() }) {
        self.keeping = keeping
        self.profile = profile
        self.catalogue = catalogue
        self.log = log
        self.phrases = phrases
        self.calendar = calendar
        self.now = now
        heading = viewer.map(phrases.history.history(of:)) ?? phrases.history.history
    }

    public var isEmpty: Bool { days.isEmpty }

    /// Read from the newest: when the page appears and at every return to
    /// it, since a play begun from a title's page is a new line.
    public func refresh() async {
        reading += 1
        let mine = reading
        do {
            let page = try await keeping.page(before: nil, of: profile)
            await name(page.lines)
            guard mine == reading, !Task.isCancelled else { return }
            (lines, more, hasMore) = (page.lines, page.more, page.more != nil)
            draw()
            state = .read
            problem = nil
        } catch {
            guard mine == reading, !Task.isCancelled else { return }
            log.note("history: the server was not asked for the plays: \(Self.why(error))")
            // What was read before stays under a sentence; a page that
            // had nothing says only the sentence.
            if lines.isEmpty { state = .failed(sentence(for: error, else: phrases.history.couldNotBeRead)) } else { problem = sentence(for: error, else: phrases.history.couldNotBeRead) }
        }
    }

    /// The plays before the ones that show.
    public func readMore() async {
        guard let mark = more, !isReadingMore else { return }
        isReadingMore = true
        defer { isReadingMore = false }
        let mine = reading
        do {
            let page = try await keeping.page(before: mark, of: profile)
            await name(page.lines)
            guard mine == reading, !Task.isCancelled else { return }
            // A line that began while the page was open may be told twice.
            let known = Set(lines.map(\.id))
            lines += page.lines.filter { !known.contains($0.id) }
            (more, hasMore) = (page.more, page.more != nil)
            draw()
            problem = nil
        } catch {
            guard mine == reading else { return }
            log.note("history: the server was not asked for earlier plays: \(Self.why(error))")
            problem = sentence(for: error, else: phrases.history.couldNotBeRead)
        }
    }

    /// One play taken out of the history, on every device. Where its film
    /// stands is not changed.
    public func forget(_ row: Row) async {
        do {
            try await keeping.forget(line: row.id, of: profile)
            lines.removeAll { $0.id == row.id }
            draw()
            problem = nil
        } catch {
            log.note("history: the server was not told to forget a play: \(Self.why(error))")
            problem = sentence(for: error, else: phrases.history.couldNotBeForgotten)
        }
    }

    /// Every play taken out.
    public func forgetAll() async {
        do {
            try await keeping.forgetAll(of: profile)
            reading += 1
            (lines, more, hasMore) = ([], nil, false)
            draw()
            state = .read
            problem = nil
        } catch {
            log.note("history: the server was not told to forget every play: \(Self.why(error))")
            problem = sentence(for: error, else: phrases.history.couldNotBeForgotten)
        }
    }

    // MARK: what a line is called

    /// Asks the catalogue what the titles of some lines are, a few at a
    /// time, where it was not asked before.
    private func name(_ lines: [HistoryLine]) async {
        var asked = Set<String>()
        let unknown = lines.compactMap { line -> Title? in
            let id = line.playable.titleID
            guard details[id] == nil, asked.insert(id).inserted else { return nil }
            let isSeries: Bool
            if case .episode = line.playable { isSeries = true } else { isSeries = false }
            return Title(id: id, kind: isSeries ? .series : .film, name: "")
        }
        var first = 0
        while first < unknown.count {
            let some = unknown[first..<min(first + Self.askedAtOnce, unknown.count)]
            let found = await withTaskGroup(of: (String, TitleDetail?).self) { group in
                for title in some {
                    group.addTask { [catalogue] in (title.id, try? await catalogue.detail(of: title)) }
                }
                var all: [(String, TitleDetail?)] = []
                for await one in group { all.append(one) }
                return all
            }
            for (id, detail) in found { details[id] = detail }
            first += Self.askedAtOnce
        }
    }

    // MARK: drawing

    private func draw() {
        let moment = now()
        var byDay: [(day: Date, rows: [Row])] = []
        for line in lines.sorted(by: { $0.began > $1.began }) {
            let day = calendar.startOfDay(for: line.began)
            if byDay.last?.day == day {
                byDay[byDay.count - 1].rows.append(row(of: line))
            } else {
                byDay.append((day, [row(of: line)]))
            }
        }
        let today = calendar.startOfDay(for: moment)
        let drawn = byDay.map { one in
            let heading: String
            switch calendar.dateComponents([.day], from: one.day, to: today).day {
            case 0: heading = phrases.history.today
            case 1: heading = phrases.history.yesterday
            default: heading = phrases.weekdayAndDay(one.day, now: moment, calendar: calendar)
            }
            return Day(id: one.day, heading: heading, rows: one.rows)
        }
        if drawn != days { days = drawn }
    }

    private func row(of line: HistoryLine) -> Row {
        let words = phrases.history
        let id = line.playable.titleID
        let detail = details[id]
        let isSeries: Bool
        var episode: String?
        if case .episode(_, let season, let number) = line.playable {
            isSeries = true
            let listed = detail?.episodes.first { $0.season == season && $0.number == number }
            let place = Episode(seriesID: id, season: season, number: number).place
            episode = [place, listed?.name].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
        } else {
            isSeries = false
        }
        let title = detail?.title ?? Title(id: id, kind: isSeries ? .series : .film, name: "")
        let name = title.name.isEmpty ? words.aTitleNotLookedUp : title.name
        let far: String
        let fraction: Double
        switch line.reach {
        case .watched:
            (far, fraction) = (words.watched, 1)
        case .left(let position, let duration):
            (far, fraction) = (words.left(at: ClockText.of(position), of: ClockText.of(duration)), min(1, max(0, position / duration)))
        }
        let hour = phrases.hour(line.began, in: calendar.timeZone)
        let device = line.here ? words.onThisDevice : line.device.map { words.on($0.name) } ?? words.onADeviceNoLongerPaired
        let called = episode.map { "\(name), \($0)" } ?? name
        return Row(id: line.id, playable: line.playable, title: title, name: name, episode: episode, far: far, fraction: fraction, hour: hour,
                   device: device, spoken: words.row(called, far, hour, device))
    }

    // MARK: why

    private func sentence(for error: any Error, else other: String) -> String {
        if case StandingRefusal.busy = error { return phrases.history.guestIsBusy }
        return other
    }

    private static func why(_ error: any Error) -> String {
        switch error {
        case StandingRefusal.busy: return "a guest changed more than a guest may."
        case StandingRefusal.noSuchProfile: return "the server has no such profile."
        default: return (error as? Failure)?.message ?? "the request failed."
        }
    }
}

public extension HistoryKeeping {
    /// Every play of a profile taken out of the server's history, behind
    /// whatever asked for it: "Clear history" in the settings waits for
    /// nobody. Where the server could not be told, the log says so, and
    /// the plays stay until they are forgotten on the history's own page.
    /// True once it is done.
    @discardableResult
    func forgetAllBehind(of profile: String, log: any EventLog) -> Task<Bool, Never> {
        Task {
            do {
                try await forgetAll(of: profile)
                return true
            } catch {
                log.note("history: the server was not told to forget every play: \((error as? Failure)?.message ?? "the request failed.") They stay until they are forgotten on the history's page")
                return false
            }
        }
    }
}
