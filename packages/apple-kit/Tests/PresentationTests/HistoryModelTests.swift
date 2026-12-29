import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The page of a profile's plays: what the server says, by day, with what
/// the catalogue calls each title; and what is forgotten there.
@MainActor
@Suite struct HistoryModelTests {
    /// A Saturday, 21:40 in UTC.
    private static let now = Date(timeIntervalSince1970: 1_798_243_200 + 21 * 3600 + 40 * 60)
    private static let film = Title(id: "tt0063350", kind: .film, name: "A film")
    private static let series = Title(id: "tt0108778", kind: .series, name: "A series")
    private static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private static func ago(_ hours: Double) -> Date { now.addingTimeInterval(-hours * 3600) }

    private static func line(_ id: Int, _ playable: Playable, _ reach: HistoryLine.Reach = .watched(duration: nil), hoursAgo: Double,
                             on device: String? = "The television", here: Bool = false) -> HistoryLine {
        HistoryLine(id: String(format: "%016x", id), playable: playable, reach: reach, began: ago(hoursAgo),
                    device: device.map { HistoryLine.Device(name: $0, platform: "tvos") }, here: here)
    }

    private final class Asked: @unchecked Sendable {
        private let lock = NSLock()
        private var ids: [String] = []
        var all: [String] { lock.withLock { ids } }
        func note(_ id: String) { lock.withLock { ids.append(id) } }
    }

    private static func model(_ history: FakeHistory, asked: Asked = Asked(), unknown: Set<String> = [], viewer: String? = nil, log: RecordingLog = RecordingLog(),
                              phrases: Phrasebook = .of(.english, on: .mac)) -> HistoryModel {
        let (film, series) = (Self.film, Self.series)
        let catalogue = FakeCatalogue(onDetail: { title in
            asked.note(title.id)
            if unknown.contains(title.id) { throw Failure("The catalogue did not answer.") }
            if title.kind == .film { return TitleDetail(title: film) }
            return TitleDetail(title: series, episodes: [Episode(seriesID: series.id, season: 2, number: 5, name: "The fifth")])
        })
        return HistoryModel(keeping: history, profile: "everyone", catalogue: catalogue, log: log, viewer: viewer, phrases: phrases, calendar: utc) { now }
    }

    @Test func thePlaysAreDrawnByDayTheNewestFirstEachWithItsDevice() async {
        let page = HistoryPage(lines: [
            Self.line(1, .film(titleID: Self.film.id), hoursAgo: 0, here: true),
            Self.line(2, .episode(seriesID: Self.series.id, season: 2, number: 5), .left(position: 1867, duration: 2700), hoursAgo: 2.5),
            Self.line(3, .episode(seriesID: Self.series.id, season: 9, number: 1), hoursAgo: 26, on: nil),
            Self.line(4, .film(titleID: Self.film.id), hoursAgo: 24 * 400),
        ])
        let asked = Asked()
        let model = Self.model(FakeHistory(pages: ["": .success(page)]), asked: asked)
        #expect(model.state == .reading && model.isEmpty && model.heading == "History")
        await model.refresh()
        #expect(model.state == .read && !model.hasMore && model.problem == nil)
        #expect(model.days.map(\.heading) == ["Today", "Yesterday", "Friday, 21 November 2025"])
        #expect(model.days.map { $0.rows.map(\.id) } == [["0000000000000001", "0000000000000002"], ["0000000000000003"], ["0000000000000004"]])
        let first = model.days[0].rows[0]
        #expect(first.name == "A film" && first.episode == nil && first.far == "Watched" && first.fraction == 1 && first.hour == "21:40" && first.device == "On this Mac")
        #expect(first.title == Self.film && first.spoken == "A film, Watched, 21:40, On this Mac")
        let second = model.days[0].rows[1]
        #expect(second.name == "A series" && second.episode == "S2 · E5 · The fifth" && second.far == "To 31:07 of 45:00" && second.hour == "19:10")
        #expect(second.device == "On The television" && abs(second.fraction - 1867.0 / 2700) < 0.0001 && second.title == Self.series)
        #expect(second.spoken == "A series, S2 · E5 · The fifth, To 31:07 of 45:00, 19:10, On The television")
        // An episode the catalogue does not list is called by its place, and
        // a device that is gone is said to be so.
        let third = model.days[1].rows[0]
        #expect(third.episode == "S9 · E1" && third.device == "On a device that is no longer paired")
        // The catalogue is asked once a title, whatever its lines.
        #expect(asked.all.sorted() == [Self.film.id, Self.series.id])
    }

    @Test func aDayIsWhereTheDeviceIsAndSaysItsYearOnlyWhenItIsAnother() async {
        let page = HistoryPage(lines: [Self.line(1, .film(titleID: Self.film.id), hoursAgo: 22), Self.line(2, .film(titleID: Self.film.id), hoursAgo: 24 * 3)])
        let model = Self.model(FakeHistory(pages: ["": .success(page)]), viewer: "Ana", phrases: .of(.romanian, on: .appleTV))
        await model.refresh()
        // 23:40 of the day before is yesterday; three days back is a day by its name.
        #expect(model.heading == "Istoricul lui Ana" && model.days.map(\.heading) == ["Ieri", "Miercuri, 23 decembrie"])
        #expect(model.days[0].rows[0].far == "Văzut" && model.days[0].rows[0].device == "Pe The television")
    }

    @Test func earlierPlaysAreAskedForByTheMarkAndComeAfter() async {
        let history = FakeHistory(pages: [
            "": .success(HistoryPage(lines: [Self.line(1, .film(titleID: Self.film.id), hoursAgo: 1)], more: "k-1")),
            "k-1": .success(HistoryPage(lines: [Self.line(1, .film(titleID: Self.film.id), hoursAgo: 1), Self.line(2, .film(titleID: Self.film.id), hoursAgo: 30)])),
        ])
        let model = Self.model(history)
        await model.readMore()
        #expect(history.asked.isEmpty)
        await model.refresh()
        #expect(model.hasMore && model.days.count == 1)
        await model.readMore()
        // A line told twice is drawn once.
        #expect(!model.hasMore && model.days.map { $0.rows.map(\.id) } == [["0000000000000001"], ["0000000000000002"]])
        #expect(history.asked == [nil, "k-1"])
        await model.readMore()
        #expect(history.asked.count == 2)
        // Read again from the newest, the page is the first one again.
        await model.refresh()
        #expect(model.hasMore && model.days.count == 1)
    }

    @Test func aPlayIsForgottenByItsRowAndAllOfThemByThePage() async {
        let page = HistoryPage(lines: [Self.line(1, .film(titleID: Self.film.id), hoursAgo: 1), Self.line(2, .film(titleID: Self.film.id), hoursAgo: 30)], more: "k-1")
        let history = FakeHistory(pages: ["": .success(page)])
        let model = Self.model(history)
        await model.refresh()
        await model.forget(model.days[0].rows[0])
        #expect(history.forgotten == ["0000000000000001"] && model.days.map { $0.rows.map(\.id) } == [["0000000000000002"]] && model.hasMore)
        await model.forgetAll()
        #expect(history.forgotAll == 1 && model.isEmpty && !model.hasMore && model.state == .read && model.problem == nil)
    }

    @Test func whatTheServerDidNotTakeIsSaidAndNothingIsTakenOutHere() async {
        let page = HistoryPage(lines: [Self.line(1, .film(titleID: Self.film.id), hoursAgo: 1)])
        let log = RecordingLog()
        let history = FakeHistory(pages: ["": .success(page)], refusals: [StandingRefusal.busy, Failure("The server did not answer.")])
        let model = Self.model(history, log: log)
        await model.refresh()
        await model.forget(model.days[0].rows[0])
        #expect(model.problem == "The server takes no more changes for a moment. Try again shortly." && model.days[0].rows.count == 1)
        await model.forgetAll()
        #expect(model.problem == "The server could not be told to forget it." && model.days[0].rows.count == 1 && history.forgotAll == 0)
        await model.forget(model.days[0].rows[0])
        #expect(model.problem == nil && model.isEmpty)
        // The log says what failed, and names no title.
        #expect(log.lines.count == 2 && log.lines.allSatisfy { $0.hasPrefix("history: ") && !$0.contains("tt0063350") })
    }

    @Test func aServerThatDoesNotAnswerIsSaidSoAndWhatWasReadStays() async {
        let history = FakeHistory(pages: ["": .failure(Failure("The server did not answer."))])
        let model = Self.model(history)
        await model.refresh()
        #expect(model.state == .failed("The history could not be read from the server.") && model.isEmpty)
        history.answer(.success(HistoryPage(lines: [Self.line(1, .film(titleID: Self.film.id), hoursAgo: 1)])))
        await model.refresh()
        #expect(model.state == .read && model.days.count == 1)
        history.answer(.failure(Failure("The server did not answer.")))
        await model.refresh()
        #expect(model.state == .read && model.days.count == 1 && model.problem == "The history could not be read from the server.")
    }

    /// "Clear history" in the settings takes every play out behind it, and
    /// where the server cannot be told the log says so.
    @Test func everyPlayIsForgottenBehindWhateverAskedForIt() async {
        let log = RecordingLog()
        let history = FakeHistory(refusals: [Failure("The server did not answer.")])
        #expect(await history.forgetAllBehind(of: "everyone", log: log).value == false)
        #expect(history.forgotAll == 0 && log.lines.count == 1 && log.lines[0].hasPrefix("history: the server was not told to forget every play: The server did not answer."))
        #expect(await history.forgetAllBehind(of: "everyone", log: log).value)
        #expect(history.forgotAll == 1 && log.lines.count == 1)
    }

    /// A title the catalogue could not be asked about is a row all the
    /// same, to be forgotten or looked at later; it is asked about again
    /// at the next reading.
    @Test func aTitleTheCatalogueCannotNameIsStillARow() async {
        let page = HistoryPage(lines: [Self.line(1, .film(titleID: "tt0025316"), hoursAgo: 1)])
        let asked = Asked()
        let model = Self.model(FakeHistory(pages: ["": .success(page)]), asked: asked, unknown: ["tt0025316"])
        await model.refresh()
        let row = model.days[0].rows[0]
        #expect(row.name == "A title that could not be looked up" && row.title == Title(id: "tt0025316", kind: .film, name: ""))
        await model.refresh()
        #expect(asked.all == ["tt0025316", "tt0025316"])
    }
}
