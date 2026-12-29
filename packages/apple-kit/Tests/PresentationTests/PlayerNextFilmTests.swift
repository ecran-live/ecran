import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The next film of a collection, suggested at a film's end: in the
/// credits' corner and on a card at the end of the file, where it has
/// something to play; nothing of it starts by itself.
@MainActor
@Suite struct PlayerNextFilmTests {
    private static let avengers = Title(id: "tt0848228", kind: .film, name: "The Avengers", year: "2012")
    private static let ultron = Title(id: "tt2395427", kind: .film, name: "Avengers: Age of Ultron", year: "2015")
    private static let infinityWar = Title(id: "tt4154756", kind: .film, name: "Avengers: Infinity War", year: "2018")
    private static let endgame = Title(id: "tt4154796", kind: .film, name: "Avengers: Endgame", year: "2019")
    private static let doomsday = Title(id: "tt21357150", kind: .film, name: "Avengers: Doomsday", year: "2026")
    private static let films = [avengers, ultron, infinityWar, endgame, doomsday]
    private static let seconds = 8478.0

    @MainActor
    private final class Play {
        let engine = FakePlaybackEngine()
        let log = RecordingLog()
        let history = MemoryWatchHistory()
        let source = Counter()
        var now = Date(timeIntervalSince1970: 1_797_000_000)
        private(set) var model: PlayerModel!

        init(_ film: Title, leadsTo related: RelatedTitles?, finished: [Title] = []) {
            for (index, title) in finished.enumerated() {
                history.record(WatchEntry(playable: .film(titleID: title.id), title: title, position: 0, duration: 8000, watched: true,
                                          at: Date(timeIntervalSince1970: 1_796_000_000 + Double(index))))
            }
            let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "A.Film.1080p",
                                url: URL(string: "https://server.test/e1.secret-token/file/a"))
            let asked = source
            model = PlayerModel(request: PlaybackRequest(playable: .film(titleID: film.id), row: row, heading: film.name, title: film),
                                engine: engine, host: FakePlaybackHost(), display: FakeDisplay(), history: history,
                                choices: MemoryTrackChoices(), looks: MemorySubtitleLook(), catalogue: FakeCatalogue(),
                                source: FakeStreamSource { _ in
                                    asked.bump()
                                    return []
                                }, tap: FakePlaybackTap(), skips: FakeSkipSource(),
                                related: related.map { leads in FakeRelated { _ in leads } }, next: NextTogether(keeping: FakeNext.following(in: FakeCatalogue()), profile: "ana", log: RecordingLog()), log: log) { [unowned self] in self.now }
        }

        func at(_ event: EngineEvent) { model.handle(TimedEngineEvent(at: now, event)) }
        func pass(_ seconds: Double) { now = now.addingTimeInterval(seconds) }

        func begin(chapters: [Chapter] = []) async {
            _ = model.begin()
            at(.duration(PlayerNextFilmTests.seconds))
            at(.chapters(chapters))
            pass(1)
            at(.firstFrame)
            at(.position(0))
            at(.sample(EngineSample(ahead: 20.7, localBytes: 40_000_000, sizeBytes: 900_000_000, durationKnown: true)))
            at(.paused(false))
            var p = 0.04
            while p <= 2.0001 {
                pass(0.04)
                at(.position(p))
                p += 0.04
            }
            await model.askingSkips?.value
            await model.lookingAhead?.value
        }

        func plays(to place: Double) {
            pass(max(0, place - model.screen.position))
            at(.position(place))
        }

        func playsToItsEnd() {
            plays(to: PlayerNextFilmTests.seconds - 1)
            pass(1)
            at(.endOfFile(true))
        }

        func secondsPass(_ count: Int) {
            for _ in 0..<count {
                pass(1)
                at(.sample(EngineSample(complete: true, durationKnown: true)))
            }
        }

        func said(_ line: String) -> Bool { log.lines.contains("play: \(line)") }
    }

    private static let collection = RelatedTitles(collection: .init(name: "The Avengers Collection", films: films), notHere: [doomsday.id])

    @Test func theEndOfAFilmSuggestsTheNextOfItsCollectionAndNothingStartsByItself() async {
        let play = Play(Self.ultron, leadsTo: Self.collection, finished: [Self.endgame])
        await play.begin()
        #expect(play.said("next film: Avengers: Infinity War follows in \"The Avengers Collection\"; it is suggested at the end, and nothing is fetched for it"))
        // The film is whole on the Apple TV: nothing is asked or kept ready for the next one.
        play.at(.sample(EngineSample(complete: true, durationKnown: true)))
        #expect(play.source.value == 0)
        #expect(!play.model.screen.controls.contains(.nextEpisode))
        play.playsToItsEnd()
        #expect(play.model.screen.phase == .ended)
        let card = play.model.screen.question
        #expect(card?.isAFilm == true)
        #expect(card?.intent.title == Self.infinityWar)
        #expect(card?.collection == "The Avengers Collection")
        #expect(card?.focus == .goOn)
        #expect(play.model.screen.next == nil)
        #expect(play.said("next film: Avengers: Infinity War is suggested at the end of the file, \"Play\" under the focus; nothing starts by itself"))
        // However long nobody chooses.
        play.secondsPass(900)
        #expect(play.model.handOver == nil && !play.model.isOver)
        #expect(play.model.screen.question != nil)
    }

    @Test func theCardComesAtAnEndThePlayerOnlyPausedAt() async {
        let play = Play(Self.ultron, leadsTo: Self.collection)
        await play.begin()
        // A jump into the film's last seconds: the player plays them out,
        // pauses itself there and says no end of file.
        play.plays(to: Self.seconds - 1)
        play.pass(1)
        play.at(.paused(true))
        #expect(play.said("end of file"))
        #expect(play.model.screen.phase == .ended)
        #expect(play.model.screen.question?.intent.title == Self.infinityWar)
        #expect(play.model.screen.question?.focus == .goOn)
    }

    @Test func playOnTheCardPlaysTheNextFilmAsAPressOfPlayDoes() async {
        let play = Play(Self.ultron, leadsTo: Self.collection)
        await play.begin()
        play.playsToItsEnd()
        play.model.select()
        #expect(play.said("remote: Play, at the next film's card"))
        // No version was taken for it ahead: its play asks the server.
        #expect(play.model.handOver == PlayIntent(title: Self.infinityWar))
        #expect(play.model.handOver?.row == nil)
    }

    @Test func rightIsBackWhichLeavesThePlayerAndLeftIsPlayAgain() async {
        let play = Play(Self.ultron, leadsTo: Self.collection)
        await play.begin()
        play.playsToItsEnd()
        play.model.move(.right)
        #expect(play.model.screen.question?.focus == .stop)
        play.model.move(.left)
        #expect(play.model.screen.question?.focus == .goOn)
        play.model.move(.right)
        play.model.select()
        #expect(play.said("remote: Back, at the next film's card"))
        #expect(play.model.isOver && play.model.handOver == nil)
    }

    @Test func aNextFilmWithNothingToPlayIsNotSuggestedAndNoLaterOneInItsPlace() async {
        let play = Play(Self.endgame, leadsTo: Self.collection)
        await play.begin()
        #expect(play.said("next film: Avengers: Doomsday follows and has nothing to play yet: nothing is suggested"))
        play.playsToItsEnd()
        // The film ends as it always did: back to where it was opened from.
        #expect(play.model.isOver && play.model.screen.question == nil)
    }

    @Test func aFilmOfNoCollectionOrTheLastOfOneOrAServerThatSaysNothingEndsAsBefore() async {
        for related in [RelatedTitles(similar: [Self.avengers]), RelatedTitles(collection: .init(name: "Two", films: [Self.avengers, Self.ultron])), nil] {
            let play = Play(Self.ultron, leadsTo: related)
            await play.begin()
            play.playsToItsEnd()
            #expect(play.model.isOver && play.model.screen.question == nil)
        }
    }

    @Test func aFilmFinishedAlreadyIsPassedOver() async {
        let play = Play(Self.avengers, leadsTo: Self.collection, finished: [Self.ultron])
        await play.begin()
        play.playsToItsEnd()
        #expect(play.model.screen.question?.intent.title == Self.infinityWar)
    }

    @Test func inTheCreditsTheCornerOffersItAndNoSecondsRun() async {
        let play = Play(Self.ultron, leadsTo: Self.collection)
        await play.begin(chapters: [Chapter(start: 0, name: "Part 01"), Chapter(start: 8000, name: "Credits")])
        play.plays(to: 8010)
        play.secondsPass(60)
        let offer = play.model.screen.next
        #expect(offer?.isAFilm == true)
        #expect(offer?.line == "Avengers: Infinity War · 2018")
        #expect(offer?.startsIn == nil && offer?.stays == nil)
        #expect(play.model.handOver == nil)
        // The centre takes the offer.
        play.model.select()
        #expect(play.model.handOver == PlayIntent(title: Self.infinityWar))
    }
}
