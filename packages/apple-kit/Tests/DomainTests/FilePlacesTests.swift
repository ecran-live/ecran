import Domain
import Foundation
import Testing

/// Where a file's next play reads first, from where its last play read.
/// The numbers are one film's, as a play of it had them: a 17.3 GB file
/// of 2 h 21, its index 196 kB before its end, taken up at 57:32, where
/// the player first went to byte 6 998 429 852 and then back to byte
/// 6 970 518 039.
@Suite struct FilePlacesTests {
    private let size: Int64 = 17_255_239_608
    private let duration = 8478.784
    private let index: Int64 = 17_255_043_547

    /// Left at 57:32, to be fetched from a few megabytes before what that play first read.
    private var leftAtUltron: FilePlaces {
        FilePlaces(size: size, index: index, left: .init(seconds: 3452, byte: 6_965_000_000), duration: duration)
    }

    @Test func aPlayFromTheStartReadsTheIndexFirstAndNothingElse() {
        #expect(leftAtUltron.first(startingAt: nil) == [index])
        #expect(leftAtUltron.first(startingAt: 0) == [index])
        // Nothing remembered of an index (one at the head): nothing to fetch for a start.
        #expect(FilePlaces(size: size).first(startingAt: nil) == [])
    }

    @Test func aPlayTakenUpWhereItWasLeftReadsTheIndexAndThenThePlaceKeptForThatMoment() {
        #expect(leftAtUltron.first(startingAt: 3452) == [index, 6_965_000_000])
        // Taken up three seconds earlier (the history's place, not the last one heard of): three seconds of film earlier in the file.
        let earlier = leftAtUltron.first(startingAt: 3449)
        #expect(earlier.count == 2 && earlier[0] == index)
        let moved = 6_965_000_000 - earlier[1]
        #expect(moved > 5_000_000 && moved < 7_000_000)
    }

    @Test func aPlaceLeftFarFromWhereThePlayBeginsSaysNothing() {
        // "From the beginning" is nil; a jump of more than five minutes is too far.
        #expect(leftAtUltron.first(startingAt: 3452 + 301) == [index])
        #expect(leftAtUltron.first(startingAt: 3452 - 301) == [index])
        #expect(leftAtUltron.first(startingAt: 3452 - 299).count == 2)
        // Left in the film's first seconds: the head is fetched anyway.
        let early = FilePlaces(size: size, index: index, left: .init(seconds: 8, byte: 0), duration: duration)
        #expect(early.first(startingAt: 8) == [index])
    }

    @Test func theIndexIsWhereAnOpeningFirstWaitsInTheFilesLastTwentieth() {
        var places = FilePlaces(size: size)
        // More of the head, the place the play is taken up from, past the file's end: not an index.
        let head = places.openingWanted(3_000_000)
        let place = places.openingWanted(9_000_000_000)
        let past = places.openingWanted(size)
        #expect(!head && !place && !past)
        #expect(places.index == nil)
        // The first wait at the file's end is the index, and whoever asks stops asking there:
        // the next waits are further on in the index, or at the place the play is taken up from.
        let found = places.openingWanted(index)
        #expect(found)
        #expect(places.index == index)
        // A later play that waits for it somewhere else (the file's index remembered wrongly) puts it right.
        var wrong = FilePlaces(size: size, index: size - 16_000)
        let righted = wrong.openingWanted(index)
        #expect(righted)
        #expect(wrong.index == index)
    }

    /// A film read steadily: 2 MB to the second, the player's reading 5 s of film ahead of the play.
    private func trail(from start: Double, to end: Double, rate: Double = 2_000_000) -> ReadingTrail {
        var trail = ReadingTrail()
        for second in stride(from: start, through: end, by: 1) {
            trail.reading(seconds: second, byte: Int64(second * rate))
        }
        return trail
    }

    @Test func thePlaceKeptForAMomentIsWhereThePlayerWasReadingTwentySecondsOfFilmBefore() {
        var places = FilePlaces(size: size, index: index)
        // The play is at 57:32 and has taken in the film to 57:37.
        places.playing(at: 3452, trail: trail(from: 3400, to: 3457), duration: duration)
        // Twenty seconds before 57:32 the player had read up to the byte of 57:12.
        #expect(places.left == .init(seconds: 3452, byte: Int64(6_864_000_000)))
        #expect(places.duration == duration)
    }

    @Test func aTrailThatDoesNotGoBackThatFarIsCarriedBackAtTheFilmsAverageRate() throws {
        var places = FilePlaces(size: size, index: index)
        // A jump to 20:16, played for 18 s: the trail begins at the jump.
        // (As a play in the simulator had it: it then first read byte 2 442 690 901.)
        var short = ReadingTrail()
        short.reading(seconds: 1222, byte: 2_455_000_000)
        short.reading(seconds: 1239.9, byte: 2_486_453_725)
        places.playing(at: 1234, trail: short, duration: duration)
        let byte = try #require(places.left?.byte)
        #expect(byte < 2_442_690_901)
        #expect(2_442_690_901 - byte < 16_000_000)
        // A stretch of the film heavier than its average (2.7 MB to the second against 2.0), left 17 s
        // after it was taken up with the player 20 s of film ahead: the same play, taken up again at
        // 20:52, first read byte 2 484 048 187. Carried back at the trail's own rate, the guess is before that.
        var heavy = ReadingTrail()
        for step in 0...17 {
            heavy.reading(seconds: 1257 + Double(step), byte: 2_520_000_000 + Int64(step) * 2_700_000)
        }
        let guess = try #require(heavy.byte(before: 1252, size: size, duration: duration))
        #expect(guess < 2_484_048_187)
        #expect(2_484_048_187 - guess < 64_000_000)
    }

    @Test func aJumpBeginsTheTrailAnewAndTheIndexBeingReadIsNotAPlace() {
        var jumped = trail(from: 100, to: 160)
        // Back to the film's fifth minute... and what was read before says nothing.
        jumped.reading(seconds: 300, byte: 600_000_000)
        let carried = jumped.byte(before: 300, size: size, duration: duration) ?? 0
        #expect(abs(carried - (600_000_000 - Int64(20 * Double(size) / duration))) <= 1)
        // Only the last minute of film is held.
        let long = trail(from: 0, to: 600)
        #expect(long.byte(before: 600, size: size, duration: duration) == Int64(1_160_000_000))
        // Nothing on the trail, a film of unknown length: nothing.
        #expect(ReadingTrail().byte(before: 10, size: size, duration: duration) == nil)
        #expect(long.byte(before: 600, size: size, duration: 0) == nil)
        // The index being read at the file's end while the film is at 57 minutes: the place is not moved.
        var places = FilePlaces(size: size, index: index, left: .init(seconds: 3452, byte: 6_965_000_000), duration: duration)
        var atTheIndex = ReadingTrail()
        atTheIndex.reading(seconds: 3457, byte: index + 1000)
        places.playing(at: 3453, trail: atTheIndex, duration: duration)
        #expect(places.left == .init(seconds: 3452, byte: 6_965_000_000))
        // Nonsense leaves it alone too.
        places.playing(at: -1, trail: trail(from: 3400, to: 3457), duration: duration)
        places.playing(at: 3453, trail: trail(from: 3400, to: 3457), duration: 0)
        #expect(places.left?.seconds == 3452)
    }

    @Test func aFileIsNamedByWhatItPlaysAndItsReleaseWhateverItsAddress() {
        func row(_ address: String, release: String, file: String? = nil) -> StreamRow {
            StreamRow(id: 0, delivery: .ownFile, source: "Home", release: release, url: URL(string: address), fileName: file)
        }
        let film = FileKey(playable: .film(titleID: "tt2395427"), row: row("https://a.test/1", release: "Ultron.1080p"))
        let again = FileKey(playable: .film(titleID: "tt2395427"), row: row("https://a.test/2", release: "Ultron.1080p"))
        let other = FileKey(playable: .film(titleID: "tt2395427"), row: row("https://a.test/3", release: "Ultron.2160p"))
        let episode = FileKey(playable: .episode(seriesID: "tt0108778", season: 10, number: 2),
                              row: row("https://a.test/4", release: "Friends.S10", file: "Friends.S10E02.mkv"))
        #expect(film.name == "tt2395427 | Ultron.1080p")
        #expect(again.name == film.name)
        #expect(other.name != film.name)
        #expect(episode.name == "tt0108778:10:2 | Friends.S10 | Friends.S10E02.mkv")
    }
}
