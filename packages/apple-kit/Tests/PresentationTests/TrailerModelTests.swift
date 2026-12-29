import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct TrailerModelTests {
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", trailer: "H29XSxoKp80")
    private let bladeRunner = Title(id: "tt0083658", kind: .film, name: "Blade Runner", trailer: "eogpIG53Cis")
    /// As "Continue watching" has it: read back from this device, no trailer named.
    private let kept = Title(id: "tt0108778", kind: .series, name: "Friends")

    /// Names a file for every title that names a trailer.
    private struct Source: TrailerSource {
        func trailer(of title: Title) -> Trailer? {
            title.trailer.map { Trailer(titleID: title.id, file: URL(string: "https://server.test/e1.secret-token/trailer/\($0).mp4")!) }
        }
    }

    /// The moment the focus has to rest: it lasts until the test ends
    /// it, and while it is ended nobody waits at all.
    private final class Rest: @unchecked Sendable {
        private let lock = NSLock()
        private var over = false
        private var waiters: [CheckedContinuation<Void, Never>] = []

        func wait() async {
            await withCheckedContinuation { continuation in
                let goesOn = lock.withLock { () -> Bool in
                    if over { return true }
                    waiters.append(continuation)
                    return false
                }
                if goesOn { continuation.resume() }
            }
        }

        func end() {
            let all = lock.withLock { () -> [CheckedContinuation<Void, Never>] in
                over = true
                defer { waiters = [] }
                return waiters
            }
            all.forEach { $0.resume() }
        }

        func beginAgain() {
            lock.withLock { over = false }
        }
    }

    /// A page's model, the page on the screen.
    private func model(rest: Rest, log: RecordingLog = RecordingLog(), catalogue: FakeCatalogue = FakeCatalogue()) -> TrailerModel {
        let model = TrailerModel(source: Source(), catalogue: catalogue, log: log, glance: {}) { await rest.wait() }
        model.page(isOnScreen: true)
        return model
    }

    /// Ends the rest and lets the model's wait run on to its answer;
    /// `first`: a wait the focus has already left, to be let go too.
    private func rested(_ rest: Rest, _ model: TrailerModel, after first: Task<Void, Never>? = nil) async {
        rest.end()
        await first?.value
        await model.waiting?.value
        rest.beginAgain()
    }

    @Test func theServerIsToldOnceTheFocusHasStayedAMomentAndNotForATitleMerelyPassed() async {
        let glance = Rest()
        let rest = Rest()
        let source = RecordingTrailers()
        let model = TrailerModel(source: source, catalogue: FakeCatalogue(), log: RecordingLog(),
                                 glance: { await glance.wait() }, rest: { await rest.wait() })
        model.page(isOnScreen: true)
        // Passed along the row: the focus is on the next title before the moment is over.
        model.show(friends)
        let passed = model.waiting
        model.show(bladeRunner)
        glance.end()
        await passed?.value
        // It stayed on this one: the server is told, and the trailer does not play yet.
        for _ in 0..<200 where source.told.isEmpty { await Task.yield() }
        #expect(source.told == [RecordingTrailers.Told(["eogpIG53Cis"], soon: true)])
        #expect(model.playing == nil)
        rest.end()
        await model.waiting?.value
        #expect(model.playing?.titleID == bladeRunner.id)
        // A title kept without its trailer's name has nothing to say ahead: the catalogue is asked after the rest, as before.
        model.show(kept)
        await model.waiting?.value
        #expect(source.told.count == 1)
    }

    @Test func aTrailerPlaysOnceTheFocusHasRestedOnItsTitle() async {
        let rest = Rest()
        let log = RecordingLog()
        let model = model(rest: rest, log: log)
        model.show(friends)
        #expect(model.playing == nil, "nothing before the focus has rested")
        await rested(rest, model)
        #expect(model.playing?.titleID == "tt0108778")
        #expect(model.playing?.file.lastPathComponent == "H29XSxoKp80.mp4")
        #expect(log.lines == ["trailer: tt0108778 asked for, after the focus rested on it"])
        #expect(log.lines.allSatisfy { !$0.contains("secret-token") && !$0.contains("http") })
    }

    @Test func aFocusThatMovesOnAsksForNothingAndTheNextTitleWaitsItsOwnMoment() async {
        let rest = Rest()
        let model = model(rest: rest)
        model.show(friends)
        let first = model.waiting
        model.show(bladeRunner)
        #expect(model.playing == nil)
        await rested(rest, model, after: first)
        #expect(model.playing?.titleID == "tt0083658", "the title left behind never plays")
    }

    @Test func aTrailerThatPlaysStopsWhenTheFocusMovesOrThePageIsCovered() async {
        let rest = Rest()
        let log = RecordingLog()
        let model = model(rest: rest, log: log)
        model.show(friends)
        await rested(rest, model)
        #expect(model.playing != nil)
        model.show(bladeRunner)
        #expect(model.playing == nil, "at once: the artwork of the next title")
        await rested(rest, model)
        #expect(model.playing?.titleID == "tt0083658")
        // A page over this one, or another tab.
        model.page(isOnScreen: false)
        #expect(model.playing == nil && model.waiting == nil)
        #expect(log.lines.last == "trailer: tt0083658 stopped: the page is not on the screen")
        // Back on the screen, the same title has its moment again.
        model.page(isOnScreen: true)
        await rested(rest, model)
        #expect(model.playing?.titleID == "tt0083658")
    }

    @Test func aPageThatIsNotOnTheScreenAsksForNothingWhateverItsPictureComesToShow() async {
        let rest = Rest()
        let log = RecordingLog()
        // A launch that opens a play at once: the browse page is under it before its rows are there.
        let model = TrailerModel(source: Source(), catalogue: FakeCatalogue(), log: log, glance: {}) { await rest.wait() }
        model.show(nil)
        model.page(isOnScreen: true)
        model.page(isOnScreen: false)
        // The rows arrive, and the large picture has its title.
        model.show(friends)
        #expect(model.waiting == nil, "nothing waits for its moment under a page")
        await rested(rest, model)
        #expect(model.playing == nil && log.lines.isEmpty)
        // And a page that never said it was on the screen is not.
        let unseen = TrailerModel(source: Source(), catalogue: FakeCatalogue(), log: log, glance: {}) { await rest.wait() }
        unseen.show(friends)
        await rested(rest, unseen)
        #expect(unseen.playing == nil)
        // The play is left: the page is back, and its title's trailer comes after its moment.
        model.page(isOnScreen: true)
        #expect(model.playing == nil)
        await rested(rest, model)
        #expect(model.playing?.titleID == "tt0108778")
    }

    @Test func itPlaysOnceAndComesBackOnlyAfterTheFocusHasBeenElsewhere() async {
        let rest = Rest()
        let log = RecordingLog()
        let model = model(rest: rest, log: log)
        model.show(friends)
        await rested(rest, model)
        let trailer = model.playing!
        model.ended(trailer, .played)
        #expect(model.playing == nil)
        #expect(log.lines.last == "trailer: tt0108778 played to its end")
        // The same title again, as a redraw says it: nothing starts.
        model.show(friends)
        await rested(rest, model)
        #expect(model.playing == nil)
        // Away and back: its moment again, and it plays again.
        model.show(bladeRunner)
        model.show(friends)
        await rested(rest, model)
        #expect(model.playing == trailer)
    }

    @Test func aTrailerThatCannotBePlayedLeavesTheArtworkAndAnOldWordIsNotHeard() async {
        let rest = Rest()
        let log = RecordingLog()
        let model = model(rest: rest, log: log)
        model.show(friends)
        await rested(rest, model)
        let old = model.playing!
        model.ended(old, .failed)
        #expect(model.playing == nil)
        #expect(log.lines.last == "trailer: tt0108778 did not play; the artwork stays")
        // The player's word on a trailer that is no longer the one playing changes nothing.
        model.show(bladeRunner)
        await rested(rest, model)
        model.ended(old, .failed)
        #expect(model.playing?.titleID == "tt0083658")
    }

    @Test func aTitleReadBackFromThisDeviceHasTheCatalogueAskedForItsTrailer() async {
        let rest = Rest()
        let asked = Counter()
        let known = friends
        let model = model(rest: rest, catalogue: FakeCatalogue(onDetail: { title in
            asked.bump()
            return TitleDetail(title: title.id == known.id ? known : title)
        }))
        model.show(kept)
        #expect(asked.value == 0, "not before the focus has rested")
        await rested(rest, model)
        #expect(asked.value == 1)
        #expect(model.playing?.file.lastPathComponent == "H29XSxoKp80.mp4")
        // A title that names its trailer asks the catalogue nothing.
        model.show(bladeRunner)
        await rested(rest, model)
        #expect(asked.value == 1)
    }

    @Test func aTitleWithNoTrailerAnywhereKeepsItsArtwork() async {
        let rest = Rest()
        let log = RecordingLog()
        // The catalogue names none either, and then cannot be reached at all.
        let model = model(rest: rest, log: log)
        model.show(kept)
        await rested(rest, model)
        #expect(model.playing == nil)
        #expect(log.lines == ["trailer: none named for tt0108778"])
        let offline = self.model(rest: rest, catalogue: FakeCatalogue(onDetail: { _ in throw Failure("The server could not be reached.") }))
        offline.show(kept)
        await rested(rest, offline)
        #expect(offline.playing == nil)
    }
}
