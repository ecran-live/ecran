import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

/// A profile's list on this device, kept together with a server's: what
/// is told, when, and what is taken from an answer.
private let listT0 = Date(timeIntervalSince1970: 1_897_000_000)

@Suite struct ListTogetherTests {
    private static var t0: Date { listT0 }
    private static let film = Title(id: "tt0063350", kind: .film, name: "A film")
    private static let series = Title(id: "tt0108778", kind: .series, name: "A series")
    private static let other = Title(id: "tt0025316", kind: .film, name: "Another film")
    /// A file played by its address is known by no id of the catalogue's.
    private static let file = Title(id: "a-file", kind: .film, name: "A file")

    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value = listT0
        var now: Date { lock.withLock { value } }
        func advance(_ seconds: TimeInterval) { lock.withLock { value = value.addingTimeInterval(seconds) } }
    }

    private final class Rig: @unchecked Sendable {
        let server: FakeList
        let own: MemoryMyList
        let kept: MemoryListTelling
        let log = RecordingLog()
        let clock: Clock
        let together: ListTogether

        /// `list`: what is on this device's list, the first put on last.
        init(server: FakeList = FakeList(), list: [Title] = [], kept: MemoryListTelling = MemoryListTelling(), clock: Clock = Clock(),
             own: MemoryMyList? = nil, catalogue: FakeCatalogue? = nil) {
            self.server = server
            self.clock = clock
            self.own = own ?? MemoryMyList(list) { clock.now }
            self.kept = kept
            // The catalogue names a title by its id.
            let named = catalogue ?? FakeCatalogue(onDetail: { asked in
                TitleDetail(title: Title(id: asked.id, kind: asked.kind, name: "Named \(asked.id)", year: "1968"))
            })
            together = ListTogether(keeping: server, profile: "everyone", list: self.own, kept: kept, catalogue: named, log: log) { clock.now }
        }

        /// What the server was told, each tell as its titles' ids with what they say.
        var told: [[String]] { server.told.map { $0.map(ListTogetherTests.words) } }
        /// What is on this device's list, the one put on last first.
        var here: [String] { own.titles().map(\.id) }

        func said(_ line: String) -> Bool { log.lines.contains { $0.hasPrefix("list: \(line)") } }
    }

    private static func words(_ line: ListLine) -> String { "\(line.titleID) \(line.state == .on ? "on" : "off")" }

    private static func line(_ title: Title, _ state: ListLine.State, ago: TimeInterval, from now: Date = listT0) -> ListLine {
        ListLine(titleID: title.id, kind: title.kind, state: state, at: now.addingTimeInterval(-ago))
    }

    private static func changed(_ lines: [ListLine], mark: String = "k-1", whole: Bool = false) -> Result<ListChanged, any Error> {
        .success(ListChanged(lines: lines, mark: mark, whole: whole))
    }

    /// What a screen does reaches the actor behind it: a test waits for
    /// that, and then for what was to be told.
    private func settle(_ rig: Rig) async {
        for _ in 0..<20 { await Task.yield() }
        try? await Task.sleep(for: .milliseconds(20))
        await rig.together.settled()
    }

    // MARK: telling

    /// What a device had on its list before the server kept one goes up
    /// once: the one put on longest ago first, so many at once, and
    /// nothing of it a second time.
    @Test func whatADeviceAlreadyHasGoesUpOnce() async {
        let rig = Rig(server: FakeList(atOnce: 2), list: [Self.file, Self.film, Self.series, Self.other])
        await rig.together.look()
        #expect(rig.told == [["tt0025316 on", "tt0108778 on"], ["tt0063350 on"]])
        // Each as put on when the list has it.
        #expect(rig.server.told.flatMap { $0 }.map(\.at) == [3, 2, 1].map { Self.t0.addingTimeInterval(-$0) })
        #expect(rig.server.told.flatMap { $0 }.map(\.kind) == [.film, .series, .film])
        #expect(rig.server.marks == [nil])
        #expect(rig.kept.load() == ListTelling(server: "a-server", mark: "0", toldUpTo: Self.t0))
        // Nothing changed here since: nothing is told again, and the mark is said back.
        await rig.together.look(anyway: true)
        #expect(rig.told.count == 2 && rig.server.marks == [nil, "0"])
    }

    /// What is put on or taken off through the list the screens are
    /// handed is so here at once, and told behind.
    @Test func whatIsPutOnOrTakenOffIsSoHereAtOnceAndToldBehind() async {
        let rig = Rig()
        let told = rig.together.told
        told.add(Self.film)
        #expect(rig.here == ["tt0063350"] && told.contains("tt0063350") && told.titles() == [Self.film])
        await settle(rig)
        #expect(rig.told == [["tt0063350 on"]])
        rig.clock.advance(60)
        told.add(Self.series)
        told.add(Self.file)
        await settle(rig)
        #expect(rig.told == [["tt0063350 on"], ["tt0108778 on"]] && rig.here == ["a-file", "tt0108778", "tt0063350"])
        rig.clock.advance(60)
        told.remove("tt0063350")
        told.remove("a-file")
        told.remove("tt9999999")
        #expect(rig.here == ["tt0108778"])
        await settle(rig)
        #expect(rig.told.last == ["tt0063350 off"] && rig.told.count == 3)
        #expect(rig.server.told.last?.first?.at == rig.clock.now && rig.server.told.last?.first?.kind == .film)
        // Told, nothing is kept as untold.
        #expect(rig.kept.load().takenOff.isEmpty && rig.kept.load().toldUpTo == Self.t0.addingTimeInterval(60.001))
        #expect(told.entries() == rig.own.entries())
    }

    /// What could not be told is told at the next chance, by an app that
    /// was opened again in between; and a title put on again after it was
    /// taken off is said as on, and not as taken off after it.
    @Test func whatCouldNotBeToldIsToldLater() async {
        let kept = MemoryListTelling()
        let clock = Clock()
        let own = MemoryMyList([Self.film]) { clock.now }
        let down = Rig(server: FakeList(refusals: (1...9).map { _ in Failure("The server did not answer.") }), kept: kept, clock: clock, own: own)
        clock.advance(10)
        down.together.told.add(Self.series)
        await settle(down)
        clock.advance(10)
        down.together.told.remove("tt0063350")
        down.together.told.remove("tt0108778")
        await settle(down)
        #expect(down.told.isEmpty && kept.load().takenOff.map(\.titleID) == ["tt0063350", "tt0108778"])
        #expect(down.said("the server was not told of"))
        clock.advance(10)
        down.together.told.add(Self.series)
        await settle(down)
        // The app is opened again, and the server answers.
        clock.advance(600)
        let up = Rig(kept: kept, clock: clock, own: own)
        await up.together.look()
        #expect(up.told == [["tt0063350 off", "tt0108778 on"]])
        #expect(kept.load().takenOff.isEmpty && kept.load().server == "a-server")
    }

    /// A guest who told more than a guest may tells later, and nothing is
    /// lost; a server that is another one is told everything.
    @Test func aGuestToldToWaitTellsLaterAndAnotherServerIsToldEverything() async {
        let kept = MemoryListTelling()
        let clock = Clock()
        let own = MemoryMyList([Self.film]) { clock.now }
        let busy = Rig(server: FakeList(refusals: [StandingRefusal.busy]), kept: kept, clock: clock, own: own)
        await busy.together.look()
        #expect(busy.told.isEmpty && busy.said("the server was not told of 1 title(s) put on the list or taken off it: a guest told more than a guest may."))
        clock.advance(120)
        await busy.together.look()
        #expect(busy.told == [["tt0063350 on"]])
        let another = Rig(server: FakeList(server: "another-server"), kept: kept, clock: clock, own: own)
        await another.together.look()
        #expect(another.told == [["tt0063350 on"]] && another.server.marks == [nil] && kept.load().server == "another-server")
    }

    // MARK: looking

    /// What another device put on is on this device's list as of then,
    /// named by the catalogue; it is not told back, and only what changed
    /// since the mark is asked for.
    @Test func whatAnotherDevicePutOnIsTakenAndNamedByTheCatalogue() async {
        let server = FakeList(answers: [
            Self.changed([Self.line(Self.series, .on, ago: 30), Self.line(Self.other, .on, ago: 5000)], mark: "k-2"),
            Self.changed([], mark: "k-2"),
        ])
        let rig = Rig(server: server, list: [Self.film])
        let outcome = await rig.together.look()
        #expect(outcome == ListTogether.Outcome(taken: 2) && outcome.changedTheList)
        // Among the others by when each was put on.
        #expect(rig.here == ["tt0063350", "tt0108778", "tt0025316"])
        let taken = rig.own.entries()[1]
        #expect(taken.title.name == "Named tt0108778" && taken.title.kind == .series && taken.title.year == "1968" && taken.at == Self.t0.addingTimeInterval(-30))
        #expect(rig.told == [["tt0063350 on"]])
        #expect(rig.kept.load().mark == "k-2" && rig.said("2 changed on the server since the last look: 2 put on this device's list"))
        rig.clock.advance(120)
        let again = await rig.together.look()
        #expect(again == ListTogether.Outcome() && rig.server.marks == [nil, "k-2"] && rig.told.count == 1)
        // An app that is opened again does not tell them back either.
        let later = Rig(kept: rig.kept, clock: rig.clock, own: rig.own)
        await later.together.look()
        #expect(later.told.isEmpty)
    }

    /// Only "off" takes a title off here; and what this device did as
    /// lately or later stands.
    @Test func onlyOffTakesATitleOffAndWhatIsLaterHereStands() async {
        let server = FakeList(answers: [Self.changed([
            Self.line(Self.film, .off, ago: 10), Self.line(Self.other, .off, ago: 10),
            // Put on here after it was taken off there.
            Self.line(Self.series, .off, ago: 500),
            // Put on here at the moment the server says, as a server writes it.
            Self.line(Self.film, .on, ago: 3600),
        ], mark: "k-9")])
        let clock = Clock()
        let own = MemoryMyList { clock.now }
        own.put(ListEntry(title: Self.film, at: Self.t0.addingTimeInterval(-3601)))
        own.put(ListEntry(title: Self.series, at: Self.t0.addingTimeInterval(-60)))
        own.put(ListEntry(title: Self.file, at: Self.t0.addingTimeInterval(-7200)))
        let rig = Rig(server: server, kept: MemoryListTelling(ListTelling(server: "a-server", mark: "k-8", toldUpTo: Self.t0)), clock: clock, own: own)
        let outcome = await rig.together.look()
        #expect(outcome == ListTogether.Outcome(takenOff: 1, knownHere: 2))
        // What is merely in no answer stays: the file, which no server keeps.
        #expect(rig.here == ["tt0108778", "a-file"] && rig.told.isEmpty)
        // A title taken off here, which the server could not be told yet,
        // is not put on again by the server's older word.
        let unheard = FakeList(refusals: [Failure("The server did not answer."), Failure("The server did not answer.")],
                               answers: [Self.changed([Self.line(Self.series, .on, ago: 300)], mark: "k-10")])
        let again = Rig(server: unheard, kept: rig.kept, clock: clock, own: own)
        again.together.told.remove("tt0108778")
        await settle(again)
        let later = await again.together.look()
        #expect(later == ListTogether.Outcome(knownHere: 1) && again.here == ["a-file"] && again.told.isEmpty)
        #expect(rig.kept.load().takenOff.map(\.titleID) == ["tt0108778"])
    }

    /// A title the catalogue cannot be asked about is asked for again: the
    /// mark stays where it was.
    @Test func aTitleTheCatalogueCannotNameIsAskedForAgain() async {
        let asked = Counter()
        let catalogue = FakeCatalogue(onDetail: { title in
            if asked.bump() == 1 { throw Failure("The catalogue did not answer.") }
            return TitleDetail(title: Title(id: title.id, kind: title.kind, name: "Named"))
        })
        let server = FakeList(answers: [Self.changed([Self.line(Self.film, .on, ago: 30)], mark: "k-2")])
        let rig = Rig(server: server, kept: MemoryListTelling(ListTelling(server: "a-server", mark: "k-1")), catalogue: catalogue)
        let first = await rig.together.look()
        #expect(first == ListTogether.Outcome(notRead: 1) && rig.here.isEmpty && rig.kept.load().mark == "k-1")
        rig.clock.advance(120)
        let second = await rig.together.look()
        #expect(second == ListTogether.Outcome(taken: 1) && rig.here == ["tt0063350"] && rig.kept.load().mark == "k-2")
        #expect(rig.server.marks == ["k-1", "k-1"])
    }

    /// A server that does not know this device's mark began anew, or lost
    /// what it had: it is told everything this device has, but for what it
    /// said this very moment.
    @Test func aServerThatLostItsMarkIsToldEverything() async {
        let server = FakeList(answers: [Self.changed([Self.line(Self.other, .on, ago: 40)], mark: "n-1", whole: true), Self.changed([], mark: "n-3")])
        let rig = Rig(server: server, list: [Self.film, Self.series],
                      kept: MemoryListTelling(ListTelling(server: "a-server", mark: "k-7", toldUpTo: Self.t0)))
        await rig.together.look()
        await settle(rig)
        #expect(rig.told == [["tt0108778 on", "tt0063350 on"]])
        #expect(rig.here == ["tt0063350", "tt0108778", "tt0025316"] && rig.kept.load().mark == "n-1")
        #expect(rig.said("the server did not know where this device had read to"))
        // A first look is answered with everything too, and that is no loss.
        let first = Rig(server: FakeList(answers: [Self.changed([], mark: "n-1", whole: true)]), list: [Self.film])
        await first.together.look()
        await settle(first)
        #expect(first.told == [["tt0063350 on"]])
    }

    /// Looks are a minute apart at the least, unless the app came to the
    /// front; and a server that cannot be asked changes nothing.
    @Test func looksAreAMinuteApart() async {
        let rig = Rig(server: FakeList(answers: [.failure(Failure("The server did not answer.")), Self.changed([], mark: "k-1")]), list: [Self.film])
        await rig.together.look()
        #expect(rig.said("the server was not asked what changed: The server did not answer.") && rig.kept.load().mark == nil)
        rig.clock.advance(30)
        await rig.together.look()
        #expect(rig.server.marks.count == 1)
        await rig.together.look(anyway: true)
        rig.clock.advance(61)
        await rig.together.look()
        #expect(rig.server.marks == [nil, nil, "k-1"])
    }
}
