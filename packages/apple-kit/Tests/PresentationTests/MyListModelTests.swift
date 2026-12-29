import Domain
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct MyListModelTests {
    private func titles(_ count: Int, kind: Title.Kind = .series, prefix: String = "tt") -> [Title] {
        (1...count).map { Title(id: "\(prefix)\($0)", kind: kind, name: "Title \($0)") }
    }

    @Test func thePageSaysWhoseListItIsAndWhatIsOnIt() {
        let list = MemoryMyList(titles(2) + titles(1, kind: .film, prefix: "f"))
        let log = RecordingLog()
        let model = MyListModel(list: list, kept: MemoryListArrangement(), log: log, viewer: "Ana")
        #expect(model.heading == "Ana\u{2019}s List")
        #expect(model.titles == list.titles())
        #expect(model.summary == "3 titles: 2 series, 1 film")
        // Said once the page is there, and again only when it changed.
        #expect(log.lines.isEmpty)
        model.refresh()
        model.refresh()
        #expect(log.lines == ["my list: 3 on it"])
        #expect(MyListModel(list: MemoryMyList(), kept: MemoryListArrangement(), log: RecordingLog()).heading == "My List")
        #expect(MyListModel(list: MemoryMyList(), kept: MemoryListArrangement(), log: RecordingLog()).summary == "Nothing is on it yet.")
        #expect(MyListModel(list: MemoryMyList(titles(1, kind: .film)), kept: MemoryListArrangement(), log: RecordingLog()).summary == "1 film")
        #expect(MyListModel(list: MemoryMyList(titles(4, kind: .film)), kept: MemoryListArrangement(), log: RecordingLog()).summary == "4 films")
    }

    /// The list as it was made: Severance added first, The Body last.
    private var mixed: [Title] {
        [Title(id: "s3", kind: .series, name: "The Body"), Title(id: "f2", kind: .film, name: "blade runner"),
         Title(id: "s2", kind: .series, name: "A Knight of the Seven Kingdoms"), Title(id: "f1", kind: .film, name: "Zodiac"),
         Title(id: "s1", kind: .series, name: "Severance")]
    }

    @Test func thePageOpensNewestFirstAndOffersTheListByName() {
        let log = RecordingLog()
        let model = MyListModel(list: MemoryMyList(mixed), kept: MemoryListArrangement(), log: log)
        #expect(model.offersOrder)
        #expect(model.order == .added && model.kinds == .all)
        #expect(model.shown == mixed)
        // As a shelf would: "The Body" under B, "A Knight…" under K, whatever the case.
        model.show(in: .name)
        #expect(model.shown.map(\.id) == ["f2", "s3", "s2", "s1", "f1"])
        model.show(in: .name)
        model.show(in: .added)
        #expect(model.shown == mixed)
        #expect(log.lines == ["my list: shown by name", "my list: shown newest first"])
        #expect(MyListModel.Order.allCases.map { $0.label() } == ["Newest first", "A to Z"])
        // Nothing to order in a list of one.
        #expect(!MyListModel(list: MemoryMyList(titles(1)), kept: MemoryListArrangement(), log: RecordingLog()).offersOrder)
        // An article that is the whole name stays.
        #expect(MyListModel.shelfName("The") == "The" && MyListModel.shelfName("An Education") == "Education")
    }

    @Test func oneKindAtATimeWhereTheListHasBoth() {
        let list = MemoryMyList(mixed)
        let log = RecordingLog()
        let model = MyListModel(list: list, kept: MemoryListArrangement(), log: log)
        #expect(model.offeredKinds.map { $0.label() } == ["All", "Series", "Films"])
        model.show(.films)
        #expect(model.shown.map(\.id) == ["f2", "f1"])
        // The summary is of the whole list.
        #expect(model.summary == "5 titles: 3 series, 2 films")
        model.show(in: .name)
        model.show(.series)
        #expect(model.shown.map(\.id) == ["s3", "s2", "s1"])
        #expect(log.lines.contains("my list: showing films") && log.lines.contains("my list: showing series"))
        // The focus is handed on among what is shown.
        let before = model.shown.map(\.id)
        model.remove(mixed[2])
        #expect(model.heir(of: "s2", leaving: before) == "s1")

        // The last film goes: the page shows what is left, and has no kinds to offer.
        model.show(.films)
        model.remove(mixed[1])
        #expect(model.kinds == .films && model.shown.map(\.id) == ["f1"])
        model.remove(mixed[3])
        #expect(model.kinds == .all)
        #expect(model.shown.map(\.id) == ["s3", "s1"])
        #expect(model.offeredKinds.isEmpty)
        // A kind the list does not have cannot be chosen.
        model.show(.films)
        #expect(model.kinds == .all)
    }

    @Test func thePageOpensTheWayItWasLeft() {
        let kept = MemoryListArrangement()
        let log = RecordingLog()
        let model = MyListModel(list: MemoryMyList(mixed), kept: kept, log: log)
        #expect(kept.arrangement() == .standard)
        model.show(in: .name)
        model.show(.films)
        #expect(kept.arrangement() == ListArrangement(order: .name, kinds: .films))

        // The next visit, and whoever else has a store of their own.
        let again = MyListModel(list: MemoryMyList(mixed), kept: kept, log: log)
        #expect(again.order == .name && again.kinds == .films)
        #expect(again.shown.map(\.id) == ["f2", "f1"])
        again.refresh()
        #expect(log.lines.last == "my list: 5 on it, shown by name, the films only as it was left")
        let other = MyListModel(list: MemoryMyList(mixed), kept: MemoryListArrangement(), log: RecordingLog())
        #expect(other.order == .added && other.kinds == .all)

        // Back to how it opens the first time: that is kept too.
        again.show(in: .added)
        again.show(.all)
        #expect(kept.arrangement() == .standard)
    }

    @Test func aKeptKindTheListNoLongerHasShowsEverything() {
        let kept = MemoryListArrangement(ListArrangement(order: .name, kinds: .films))
        // Series only now: there are no kinds to choose from.
        let series = mixed.filter { $0.kind == .series }
        let model = MyListModel(list: MemoryMyList(series), kept: kept, log: RecordingLog())
        #expect(model.kinds == .all && model.order == .name)
        #expect(model.shown.map(\.id) == ["s3", "s2", "s1"])
        // What the page shows is what is kept.
        #expect(kept.arrangement() == ListArrangement(order: .name, kinds: .all))
    }

    @Test func aTitleTakenOffLeavesAndTheFocusHasAnHeir() {
        let all = titles(3)
        let list = MemoryMyList(all)
        let log = RecordingLog()
        let model = MyListModel(list: list, kept: MemoryListArrangement(), log: log)
        let before = model.titles.map(\.id)
        // Still there: nobody inherits.
        #expect(model.heir(of: "tt2", leaving: before) == nil)
        model.remove(all[1])
        #expect(list.titles() == [all[0], all[2]])
        #expect(log.lines.suffix(2) == ["my list: tt2 taken off", "my list: 2 on it"])
        // The one that took its place; for the last one, the new last.
        #expect(model.heir(of: "tt2", leaving: before) == "tt3")
        let then = model.titles.map(\.id)
        model.remove(all[2])
        #expect(model.heir(of: "tt3", leaving: then) == "tt1")
        // Taken off on its own page: seen at the return.
        let last = model.titles.map(\.id)
        list.remove("tt1")
        model.refresh()
        #expect(model.titles.isEmpty)
        #expect(model.heir(of: "tt1", leaving: last) == nil)
    }
}
