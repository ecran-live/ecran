import CryptoKit
import Domain
@testable import EcranServer
import Foundation
import Networking
import Playback
import Testing
import TestSupport

/// The kit's own ways to a server, against a real one and with no screen:
/// what an app does between a code on its page and a file's bytes on its
/// disk, each step through the adapter the apps use for it. Where a
/// test of `EcranServerTests` holds an adapter to the contract's example
/// files, these hold the adapters and the server to each other.
///
/// They pair one device with the stage, once, and every test asks as
/// that device. Nothing here draws a page or plays a picture: that is an
/// app's own spec.
@Suite(.enabled(if: Stage.withACatalogue != nil, "no stage: these are run by `pnpm --filter @ecran/mac e2e:kit`, which starts one"),
       .serialized, .timeLimit(.minutes(1)))
struct StageTests {
    /// The film of the stage's collection, by the id in its file's name.
    private static let film = "tt0063350"
    /// The series of the stage's collection, by the id in its folder's
    /// name: its first season's first two episodes are there.
    private static let series = "tt0046642"
    /// How an Ecran file begins, whatever is in it: Matroska's own four bytes.
    private static let matroska: [UInt8] = [0x1A, 0x45, 0xDF, 0xA3]

    /// As an app asks: a server answers for itself, and nothing it sends on is followed.
    private static let http = URLSessionHTTPExchange(userAgent: "EcranKit-tests", followsRedirects: false)

    /// The one pairing of the run: a code made here and typed by the stage as the server's owner.
    private static let joined = Task { () throws -> ServerLink in
        try await #require(Stage.here).join(http: http, as: "The kit's tests")
    }

    private let ways = EcranWays(http: StageTests.http)

    // MARK: pairing

    @Test func aDeviceIsPairedByACodeTheOwnerTypes() async throws {
        let link = try await Self.joined.value
        let stage = try #require(Stage.here)
        #expect(!link.isParted)
        let server = try #require(JoinedServer(link))
        #expect(server.address == (try ServerAddress(typed: stage.server)))
        #expect(server.name == "Ecran on a stage")
        // What is kept of it: the server's key, as a connection is held to one, and a credential.
        let kept = try #require(EcranLink(link))
        #expect(HeldKey(kept.key.bytes) != nil)
        #expect(kept.credential != nil)
    }

    // MARK: what there is to play

    @Test func theServersRowsAreItsCollectionAndItsPlugins() async throws {
        let link = try await Self.joined.value
        let source = try #require(ways.rows(on: link))
        let answer = try await source.rows()
        let collection = try #require(answer.rows.first { $0.isTheCollection })
        #expect(Set(collection.titles.map(\.id)) == [Self.film, Self.series])
        #expect(collection.titles.first { $0.id == Self.film }?.kind == .film)
        #expect(collection.titles.first { $0.id == Self.series }?.kind == .series)
        // The stand-in plugin's row, told after the name its operator gave the plugin.
        let plugins = try #require(answer.rows.first { $0.id == "media/out-of-copyright" })
        #expect(plugins.titles.contains { $0.id == Self.film })
    }

    // MARK: the catalogue

    @Test func aTitlesWordsAndItsPicturesAreTheServers() async throws {
        let link = try await Self.joined.value
        let titles = try #require(ways.titles(on: link, in: .romanian))
        // The stage's catalogue is a stand-in: made-up words, in the
        // language asked for, and pictures that are drawn.
        let film = try await titles.detail(of: Title(id: Self.film, kind: .film, name: ""))
        #expect(film.title.name == "Night of the Living Dead")
        #expect(film.title.year == "1968")
        #expect(film.overview?.hasPrefix("Cuvinte") == true)
        #expect(film.rating == "7.6")
        let series = try await titles.detail(of: Title(id: Self.series, kind: .series, name: ""))
        #expect(series.seasons.map(\.number) == [1, 2])
        #expect(series.title.year == "1954–")
        // A picture is an address of the server's own, asked for with the
        // credential over a connection held to the server's key.
        let poster = try #require(film.title.poster)
        #expect(poster.scheme == "https" && poster.path == "/v1/pictures/\(Self.film)/poster")
        #expect(titles.isOwn(poster))
        let still = try #require(series.seasons.first?.episodes.first?.still)
        for address in [poster, try #require(film.backdrop), try #require(film.title.logo), still] {
            let bytes = try #require(await titles.bytes(at: address), "\(address.path)")
            #expect(Array(bytes.prefix(4)) == [0x89, 0x50, 0x4E, 0x47], "\(address.path)")
        }
        // A film asked for as a series is none; a device with no credential
        // the server knows is handed neither words nor a picture.
        #expect(await failure { try await titles.detail(of: Title(id: Self.film, kind: .series, name: "")) } != nil)
        let stranger = try #require(EcranLink(link))
        let nobodys = try #require(Credential(String(repeating: "A", count: 22) + "." + String(repeating: "A", count: 43)))
        let unknown = EcranLink(address: stranger.address, name: stranger.name, key: stranger.key, credential: nobodys)
        let theirs = try #require(EcranWays(http: Self.http).titles(on: unknown.serverLink, in: .english))
        #expect(await theirs.bytes(at: poster) == nil)
        #expect(await failure { try await theirs.detail(of: Title(id: Self.film, kind: .film, name: "")) } != nil)
    }

    @Test func aPagesShelvesTheirTitlesAndASearchAreTheServers() async throws {
        let link = try await Self.joined.value
        let titles = try #require(ways.titles(on: link, in: .romanian))
        // Which shelves a page has is the server's to say: each comes as a
        // row with the server's word for it, and the app has words for all.
        let home = try await titles.shelves(of: .home)
        #expect(home.map(\.named) == ["series-trending", "movies-trending"] && home.allSatisfy { $0.order == .trending })
        let films = try await titles.shelves(of: .films)
        #expect(films.prefix(3).map(\.named) == ["movies-popular", "movies-new", "movies-top-rated"])
        #expect(films.count == 14 && films.allSatisfy { $0.kind == .film } && films.contains { $0.genre == "Sci-Fi" })
        let series = try await titles.shelves(of: .series)
        #expect(series.count == 12 && series.contains { $0.genre == "Sci-Fi & Fantasy" } && series.contains { $0.genre == "Action & Adventure" })
        let anime = try await titles.shelves(of: .anime)
        #expect(anime.count == 9 && anime.allSatisfy(\.anime))

        // A shelf's titles: the stand-in lists the stage's own films
        // first, then made-up ones, the last with too few votes for a
        // rating; one that has no id of IMDb's is not on it.
        let listed = try await titles.titles(onShelf: "movies-popular")
        #expect(listed.count == 8 && listed.allSatisfy { $0.kind == .film && $0.id.hasPrefix("tt") })
        #expect(listed.prefix(4).contains { $0.id == Self.film })
        #expect(listed.dropLast().allSatisfy { $0.rating == "7.6" } && listed.last?.rating == nil)
        #expect(listed.allSatisfy { $0.overview?.hasPrefix("Cuvinte") == true })
        let poster = try #require(listed.first?.poster)
        #expect(poster.path == "/v1/pictures/\(listed[0].id)/poster" && titles.isOwn(poster))
        let bytes = try #require(await titles.bytes(at: poster))
        #expect(Array(bytes.prefix(4)) == [0x89, 0x50, 0x4E, 0x47])
        #expect(try await titles.titles(onShelf: "series-popular").first?.id == Self.series)
        // A shelf the server has not is a failure, and no title.
        #expect(await failure { try await titles.titles(onShelf: "movies-awarded") } != nil)

        // A search finds by a name's letters, whatever their capitals.
        let holmes = try await titles.search("sherl")
        #expect(holmes.series.map(\.id) == [Self.series] && holmes.films.isEmpty)
        let dead = try await titles.search("LIVING dead")
        #expect(dead.films.map(\.id) == [Self.film] && dead.series.isEmpty && dead.films[0].name == "Night of the Living Dead")
        #expect(try await titles.search("a name of nothing").isEmpty)

        // A device with no credential the server knows is told none of it.
        let stranger = try #require(EcranLink(link))
        let nobodys = try #require(Credential(String(repeating: "A", count: 22) + "." + String(repeating: "A", count: 43)))
        let unknown = EcranLink(address: stranger.address, name: stranger.name, key: stranger.key, credential: nobodys)
        let theirs = try #require(EcranWays(http: Self.http).titles(on: unknown.serverLink, in: .english))
        #expect(await failure { try await theirs.shelves(of: .home) } != nil)
        #expect(await failure { try await theirs.titles(onShelf: "movies-popular") } != nil)
        #expect(await failure { try await theirs.search("sherl") } != nil)
    }

    @Test func aFilmOfTheCollectionHasAVersionAtTheServersOwnAddress() async throws {
        let row = try await theCollectionsVersion()
        let url = try #require(row.url)
        // At home a paired device asks encrypted, and holds who answers to the pairing's key.
        #expect(url.scheme == "https")
        #expect(url.path.hasPrefix("/v1/play/"))
        #expect(row.heldTo.flatMap(HeldKey.init) != nil)
        #expect((row.fileBytes ?? 0) > 0)
    }

    @Test(arguments: [1, 2]) func anEpisodeOfTheCollectionHasItsOwnFileAsAVersion(number: Int) async throws {
        let link = try await Self.joined.value
        let rows = try await ways.streams(on: link).rows(for: .episode(seriesID: Self.series, season: 1, number: number))
        let own = rows.filter { $0.fileName?.contains("S01E") == true }
        // Its own file and not its neighbour's: an episode is told by the number in its file's name.
        #expect(own.map(\.fileName) == ["Sherlock Holmes - S01E0\(number).mkv"])
        #expect(own.first?.url?.path.hasPrefix("/v1/play/") == true)
    }

    @Test func anEpisodeThatIsNotThereHasNoFileOfTheCollections() async throws {
        let link = try await Self.joined.value
        let rows = try await ways.streams(on: link).rows(for: .episode(seriesID: Self.series, season: 1, number: 3))
        #expect(rows.allSatisfy { $0.fileName?.contains("S01E") != true })
    }

    // MARK: a play

    @Test func aVersionsBytesComeWholeOverAConnectionHeldToTheServersKey() async throws {
        let row = try await theCollectionsVersion()
        let url = try #require(row.url)
        let held = try #require(row.heldTo.flatMap(HeldKey.init))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ecran-stage-\(UUID().uuidString)", isDirectory: true)
        let store = try ByteStore(directory: folder, name: "film.part")
        let downloader = Downloader(url: url, trust: { held.isShown(by: $0) }, store: store, userAgent: "EcranKit-tests")
        defer {
            downloader.stop()
            store.close(delete: true)
            try? FileManager.default.removeItem(at: folder)
        }
        let outcome = Outcome()
        downloader.onComplete = { outcome.set(.complete) }
        downloader.onFailure = { outcome.set(.failed($0)) }
        downloader.start()
        #expect(await outcome.waited(20) == .complete)

        let file = try Data(contentsOf: store.fileURL)
        #expect(Int64(file.count) == row.fileBytes)
        #expect(Array(file.prefix(4)) == Self.matroska)
    }

    @Test func aVersionsBytesAreNotTakenFromWhoShowsAnotherKey() async throws {
        let row = try await theCollectionsVersion()
        let url = try #require(row.url)
        let another = try #require(HeldKey(Array(P256.Signing.PrivateKey().publicKey.derRepresentation)))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ecran-stage-\(UUID().uuidString)", isDirectory: true)
        let store = try ByteStore(directory: folder, name: "film.part")
        let downloader = Downloader(url: url, trust: { another.isShown(by: $0) }, store: store, userAgent: "EcranKit-tests")
        defer {
            downloader.stop()
            store.close(delete: true)
            try? FileManager.default.removeItem(at: folder)
        }
        let outcome = Outcome()
        downloader.onComplete = { outcome.set(.complete) }
        downloader.onFailure = { outcome.set(.failed($0)) }
        downloader.start()
        guard case .failed = await outcome.waited(10) else {
            Issue.record("a download held to another key than the server's did not fail")
            return
        }
        #expect(downloader.snapshot().local == 0)
    }

    @Test func theServerIsToldThatAFileBeganAndAskedWhatOfItCanBeSkipped() async throws {
        let link = try await Self.joined.value
        let row = try await theCollectionsVersion()
        let request = PlaybackRequest(playable: .film(titleID: Self.film), row: row, heading: "Night of the Living Dead")
        try await ways.tap(on: link).started(request)
        // A film of the collection names nothing to skip; that the asking is answered is what is held.
        _ = try await ways.skips(on: link).times(for: request)
    }

    // MARK: who is not answered

    @Test func aCredentialTheServerDoesNotKnowOpensNothingAndItsPartingIsSaid() async throws {
        let kept = try #require(EcranLink(try await Self.joined.value))
        let unknown = try #require(Credential(String(repeating: "A", count: 22) + "." + String(repeating: "A", count: 43)))
        let stranger = EcranLink(address: kept.address, name: kept.name, key: kept.key, credential: unknown).serverLink
        let said = Said()
        ways.whenParted { _, left in said.set(left) }

        let failure = await failure { try await ways.streams(on: stranger).rows(for: .film(titleID: Self.film)) }
        #expect(failure?.reason == .notPaired)
        #expect(said.link?.isParted == true)
    }

    @Test func aServerThatShowsAnotherKeyIsNotSpokenTo() async throws {
        let kept = try #require(EcranLink(try await Self.joined.value))
        let another = Array(P256.Signing.PrivateKey().publicKey.derRepresentation)
        try #require(HeldKey(another) != nil)
        let elsewhere = EcranLink(address: kept.address, name: kept.name, key: WireBytes(another), credential: kept.credential).serverLink
        let said = Said()
        ways.whenAnotherAnswers { said.set($0) }

        let failure = await failure { try await ways.streams(on: elsewhere).rows(for: .film(titleID: Self.film)) }
        #expect(failure?.reason == .anotherServer)
        #expect(said.link == elsewhere)
    }

    // MARK: the server's own pages

    /// What an app's page of them rests on: the server answers its own
    /// pages over its own TLS at its address, to whoever holds it to its
    /// key. Nobody signs in here: the owner's password is no test's to type.
    @Test func theServersOwnPagesAnswerOverAConnectionHeldToItsKey() async throws {
        let pages = try #require(ways.pages(on: try await Self.joined.value))
        let held = try #require(pages.heldTo.flatMap(HeldKey.init))
        #expect(pages.address.scheme == "https")
        let first = try await Self.http.held(to: held).send("GET", pages.address, headers: [:], body: nil, timeout: 10)
        #expect(first.status == 200)
        let page = String(decoding: first.body, as: UTF8.self)
        #expect(page.contains("<form method=\"post\" action=\"/sign-in\">"))
        // No script from anywhere: what a page that shows them may turn off.
        #expect(first.header("Content-Security-Policy")?.contains("default-src 'none'") == true)
    }

    @Test func theServersOwnPagesAreNotTakenFromWhoShowsAnotherKey() async throws {
        let pages = try #require(ways.pages(on: try await Self.joined.value))
        let another = try #require(HeldKey(Array(P256.Signing.PrivateKey().publicKey.derRepresentation)))
        await #expect(throws: HTTPError.anotherKey) {
            _ = try await Self.http.held(to: another).send("GET", pages.address, headers: [:], body: nil, timeout: 10)
        }
    }

    // MARK: what the tests share

    /// The stage's own file among a film's versions: the stand-in plugin lists made-up ones beside it.
    private func theCollectionsVersion() async throws -> StreamRow {
        let link = try await Self.joined.value
        let rows = try await ways.streams(on: link).rows(for: .film(titleID: Self.film))
        return try #require(rows.first { $0.fileName?.hasSuffix("[\(Self.film)].mkv") == true },
                            "the collection's file is not among the film's versions: \(rows.map { $0.fileName ?? $0.release })")
    }

    /// What an asking failed with, where it failed as the app's pages are told.
    private func failure(of asking: () async throws -> some Sendable) async -> Failure? {
        do {
            _ = try await asking()
            return nil
        } catch {
            return error as? Failure
        }
    }

    /// The link a way of the kit's told of.
    private final class Said: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: ServerLink?

        func set(_ link: ServerLink) { lock.withLock { kept = link } }
        var link: ServerLink? { lock.withLock { kept } }
    }

    /// How a download ended, for whoever waits on it.
    private final class Outcome: @unchecked Sendable {
        enum End: Equatable {
            case complete
            case failed(String)
            case neither
        }

        private let lock = NSLock()
        private var end = End.neither

        func set(_ end: End) { lock.withLock { if self.end == .neither { self.end = end } } }

        func waited(_ seconds: TimeInterval) async -> End {
            let until = Date().addingTimeInterval(seconds)
            while Date() < until {
                let now = lock.withLock { end }
                if now != .neither { return now }
                try? await Task.sleep(for: .milliseconds(20))
            }
            return lock.withLock { end }
        }
    }

    // MARK: who watches

    @Test func aProfileMadeHereIsKeptByTheServerAndTakenOutAgain() async throws {
        let link = try await Self.joined.value
        let people = try #require(ways.people(on: link))
        let before = try await people.profiles()
        let id = "stage-\(UUID().uuidString.prefix(8))"
        let ana = Profile(id: id, name: "Ana \(id.suffix(4))", colour: 3, picture: "fox")
        // Said twice, it is kept once.
        try await people.keep(ana)
        try await people.keep(ana)
        #expect(try await people.profiles() == before + [ana])
        // The owner's page names her, among the home's own.
        let stage = try #require(Stage.here)
        #expect(try await stage.people().contains("<strong>\(ana.name)</strong>"))
        // Another of her name is the same person to the server, whatever its capitals: it says so.
        await #expect(throws: ProfileRefusal.taken) {
            try await people.keep(Profile(id: id + "-2", name: ana.name.uppercased(), colour: 1))
        }
        // What is no profile is kept by nobody.
        await #expect(throws: Failure.self) { try await people.keep(Profile(id: id + "-3", name: "Somebody", colour: 9)) }
        let renamed = Profile(id: id, name: "Mara \(id.suffix(4))", colour: 3)
        try await people.keep(renamed)
        #expect(try await people.profiles() == before + [renamed])
        // Taken out twice, it is gone once.
        try await people.remove(id)
        try await people.remove(id)
        #expect(try await people.profiles() == before)
        #expect(try await !stage.people().contains(id.suffix(4)))
        // The stage pairs a device of the home's own.
        #expect(try await !people.ofAGuest())
    }

    // MARK: where films stand

    @Test func whereAFilmWasLeftIsKeptByTheServerForItsProfile() async throws {
        let link = try await Self.joined.value
        let people = try #require(ways.people(on: link))
        let standings = try #require(ways.standings(on: link))
        let stage = try #require(Stage.here)
        let id = "stage-\(UUID().uuidString.prefix(8))"
        let ana = Profile(id: id, name: "Ana \(id.suffix(4))", colour: 3)
        try await people.keep(ana)
        // Nothing is kept of her yet, and that is everything there is.
        let nothing = try await standings.changed(since: nil, of: id)
        #expect(nothing.standings.isEmpty && nothing.whole)

        let film = Playable.film(titleID: "tt0063350")
        let episode = Playable.episode(seriesID: "tt0108778", season: 2, number: 5)
        let began = Date()
        try await standings.tell([Standing(playable: film, state: .left(position: 1234.5, duration: 5760), at: began.addingTimeInterval(-90)),
                                  Standing(playable: episode, state: .watched(duration: 1320), at: began.addingTimeInterval(-30))], of: id)
        let all = try await standings.changed(since: nil, of: id)
        #expect(all.whole && all.standings.map(\.playable) == [film, episode])
        #expect(all.standings.map(\.state) == [.left(position: 1234.5, duration: 5760), .watched(duration: 1320)])
        // How long ago went there and came back, by two clocks, in whole seconds.
        #expect(abs(try #require(all.standings.first).at.timeIntervalSince(began.addingTimeInterval(-90))) < 5)
        // A look where nothing changed is answered with nothing, and the same mark.
        let none = try await standings.changed(since: all.mark, of: id)
        #expect(none.standings.isEmpty && !none.whole && none.mark == all.mark)

        // What is said late takes nothing newer away; a later word stands.
        try await standings.tell([Standing(playable: film, state: .left(position: 100, duration: 5760), at: began.addingTimeInterval(-3600))], of: id)
        #expect(try await standings.changed(since: all.mark, of: id).standings.isEmpty)
        try await standings.tell([Standing(playable: film, state: .left(position: 2000, duration: 5760), at: Date())], of: id)
        let later = try await standings.changed(since: all.mark, of: id)
        #expect(later.standings.map(\.state) == [.left(position: 2000, duration: 5760)] && !later.whole && later.mark != all.mark)

        // The owner's page says how many, and never which.
        let page = try await stage.people()
        #expect(page.contains("2 films and episodes left or watched") && !page.contains("tt0063350") && !page.contains("tt0108778"))

        // Taken out, it is said to be so, and the page counts one fewer.
        try await standings.tell([Standing(playable: film, state: .forgotten, at: Date())], of: id)
        #expect(try await standings.changed(since: later.mark, of: id).standings.map(\.state) == [.forgotten])
        #expect(try await stage.people().contains("1 film or episode left or watched"))

        // A mark the server does not know is answered with everything.
        let unknown = try await standings.changed(since: "ffffffffffffffff-1", of: id)
        #expect(unknown.whole && unknown.standings.count == 2)
        // What is no place is taken by nobody, and a profile the server has not is said to be none.
        await #expect(throws: Failure.self) {
            try await EcranStageProbe.tellMoreThanAtOnce(standings, of: id)
        }
        await #expect(throws: StandingRefusal.noSuchProfile) { _ = try await standings.changed(since: nil, of: id + "-x") }

        // A profile that is taken out takes its places, and one made again under its id begins with none.
        try await people.remove(id)
        await #expect(throws: StandingRefusal.noSuchProfile) { _ = try await standings.changed(since: nil, of: id) }
        try await people.keep(ana)
        let again = try await standings.changed(since: all.mark, of: id)
        #expect(again.standings.isEmpty && again.whole)
        try await people.remove(id)
    }

    // MARK: the history

    @Test func aPlayIsALineOfItsProfilesHistoryOnThisDevice() async throws {
        let link = try await Self.joined.value
        let people = try #require(ways.people(on: link))
        let standings = try #require(ways.standings(on: link))
        let history = try #require(ways.history(on: link))
        let id = "stage-\(UUID().uuidString.prefix(8))"
        let ion = Profile(id: id, name: "Ion \(id.suffix(4))", colour: 2)
        try await people.keep(ion)
        #expect(try await history.page(before: nil, of: id) == HistoryPage(lines: []))

        let film = Playable.film(titleID: Self.film)
        let episode = Playable.episode(seriesID: Self.series, season: 1, number: 2)
        let began = Date()
        // What this device only knows of is a place, and no line.
        try await standings.tell([Standing(playable: episode, state: .watched(duration: 1320), at: began.addingTimeInterval(-86400))], of: id)
        #expect(try await history.page(before: nil, of: id).lines.isEmpty)
        // What it plays is a line, on this device; the play's next word
        // moves that line and makes no other.
        try await standings.tell([Standing(playable: film, state: .left(position: 600, duration: 5760), at: began, here: true)], of: id)
        try await standings.tell([Standing(playable: film, state: .left(position: 660, duration: 5760), at: Date(), here: true),
                                  Standing(playable: episode, state: .watched(duration: 1320), at: Date(), here: true)], of: id)
        let page = try await history.page(before: nil, of: id)
        #expect(page.more == nil && Set(page.lines.map(\.playable)) == [film, episode] && page.lines.count == 2)
        let played = try #require(page.lines.first { $0.playable == film })
        #expect(played.reach == .left(position: 660, duration: 5760) && played.here && played.device?.name == "The kit's tests")
        // The server says how long ago it began, and this device reads it into its own clock.
        #expect(abs(played.began.timeIntervalSince(began)) < 5)

        // One is forgotten, twice; where its film stands is another thing, and stays.
        try await history.forget(line: played.id, of: id)
        try await history.forget(line: played.id, of: id)
        #expect(try await history.page(before: nil, of: id).lines.map(\.playable) == [episode])
        #expect(try await standings.changed(since: nil, of: id).standings.contains { $0.playable == film })
        // All of them.
        try await history.forgetAll(of: id)
        #expect(try await history.page(before: nil, of: id).lines.isEmpty)

        await #expect(throws: StandingRefusal.noSuchProfile) { _ = try await history.page(before: nil, of: id + "-x") }
        // A profile that is taken out takes its history, and one made again under its id begins with none.
        try await standings.tell([Standing(playable: film, state: .left(position: 700, duration: 5760), at: Date(), here: true)], of: id)
        #expect(try await history.page(before: nil, of: id).lines.count == 1)
        try await people.remove(id)
        await #expect(throws: StandingRefusal.noSuchProfile) { try await history.forgetAll(of: id) }
        try await people.keep(ion)
        #expect(try await history.page(before: nil, of: id).lines.isEmpty)
        try await people.remove(id)
    }

    // MARK: what a press does

    /// What a profile has to go on with, what a title's Play means, what
    /// follows an episode and what was finished are the server's to say,
    /// from the places it was told and from its catalogue: a new episode
    /// leads, one still to come is offered nowhere, and a title is to go
    /// on with or finished, never both.
    @Test func whatAPressDoesIsWhatTheServerSaysOfItsProfilesPlaces() async throws {
        let link = try await Self.joined.value
        let people = try #require(ways.people(on: link))
        let standings = try #require(ways.standings(on: link))
        let next = try #require(ways.next(on: link, in: .english))
        let id = "stage-\(UUID().uuidString.prefix(8))"
        let maria = Profile(id: id, name: "Maria \(id.suffix(4))", colour: 4)
        try await people.keep(maria)
        let film = Title(id: Self.film, kind: .film, name: "")
        let series = Title(id: Self.series, kind: .series, name: "")
        // The stand-in catalogue's one series that is still being shown:
        // its second season's episodes yesterday, today and tomorrow.
        let going = Title(id: "tt0000902", kind: .series, name: "")
        func episode(_ season: Int, _ number: Int, of title: Title) -> Episode { Episode(seriesID: title.id, season: season, number: number) }

        // Nothing was played: nothing to go on with, nothing finished, and Play is the beginning.
        #expect(try await next.continuing(of: id).isEmpty)
        #expect(try await next.watched(of: id).isEmpty)
        #expect(try await next.next(of: film, after: nil, for: id) == NextPlay(why: .first))
        #expect(try await next.next(of: series, after: nil, for: id) == NextPlay(why: .first, episode: (1, 1)))

        // A film left, an episode finished, and three days ago the last episode of a season whose next began yesterday.
        let now = Date()
        try await standings.tell([
            Standing(playable: .film(titleID: film.id), state: .left(position: 600, duration: 5760), at: now.addingTimeInterval(-60)),
            Standing(playable: episode(1, 1, of: series).playable, state: .watched(duration: 1320), at: now.addingTimeInterval(-120)),
            Standing(playable: episode(1, 3, of: going).playable, state: .watched(duration: 1320), at: now.addingTimeInterval(-3 * 86400)),
        ], of: id)
        let lines = try await next.continuing(of: id)
        // The new episode leads, however long ago its series was played; then by the play that was last.
        #expect(lines.map(\.title.id) == [going.id, film.id, series.id])
        #expect(lines.map(\.why) == [.new, .left(position: 600, duration: 5760), .next])
        #expect(lines.map(\.episode?.playable) == [episode(2, 1, of: going).playable, nil, episode(1, 2, of: series).playable])
        // Each line has a name and its pictures, so that the row is drawn from the one answer.
        #expect(lines.map(\.title.name) == ["A series that goes on", "Night of the Living Dead", "Sherlock Holmes"])
        #expect(lines[1].title.poster?.path == "/v1/pictures/\(film.id)/poster" && lines[1].title.backdrop != nil)
        #expect(lines[0].episode?.still?.path == "/v1/pictures/\(going.id)/2/1")

        // A title's Play: the film goes on at its second, a series with the episode after the one finished.
        #expect(try await next.next(of: film, after: nil, for: id) == NextPlay(why: .left(position: 600, duration: 5760)))
        #expect(try await next.next(of: series, after: nil, for: id) == NextPlay(why: .next, episode: (1, 2)))
        // What follows an episode is the catalogue's order, into the next season; nothing follows the last,
        // nor an episode whose next is still to be shown.
        #expect(try await next.next(of: series, after: episode(1, 3, of: series), for: id) == NextPlay(why: .next, episode: (2, 1)))
        #expect(try await next.next(of: series, after: episode(2, 3, of: series), for: id) == nil)
        #expect(try await next.next(of: going, after: episode(2, 2, of: going), for: id) == nil)

        // Nothing is finished yet: each of the three is to go on with.
        #expect(try await next.watched(of: id).isEmpty)
        // The episode shown today is finished, and the next comes tomorrow: the series is finished so far.
        // The film is played to its credits: it is finished, and its Play is the film again.
        try await standings.tell([Standing(playable: episode(2, 2, of: going).playable, state: .watched(duration: 1320), at: Date())], of: id)
        try await standings.tell([Standing(playable: .film(titleID: film.id), state: .watched(duration: 5760), at: Date().addingTimeInterval(1))], of: id)
        let finished = try await next.watched(of: id)
        #expect(finished.map(\.id) == [film.id, going.id] && finished.map(\.kind) == [.film, .series])
        #expect(finished.map(\.name) == ["Night of the Living Dead", "A series that goes on"])
        #expect(try await next.continuing(of: id).map(\.title.id) == [series.id])
        #expect(try await next.next(of: film, after: nil, for: id) == NextPlay(why: .again))
        #expect(try await next.next(of: going, after: nil, for: id) == NextPlay(why: .again, episode: (1, 1)))

        // A profile the server has not is said to be none; and one that is taken out takes it all.
        await #expect(throws: StandingRefusal.noSuchProfile) { _ = try await next.continuing(of: id + "-x") }
        await #expect(throws: StandingRefusal.noSuchProfile) { _ = try await next.watched(of: id + "-x") }
        try await people.remove(id)
        await #expect(throws: StandingRefusal.noSuchProfile) { _ = try await next.continuing(of: id) }
    }

    /// A title put on a profile's list is on it for every device that
    /// asks, with when; taken off, it is said to be so; and the owner's
    /// page says how many, and never which.
    @Test func aTitlePutOnAListIsKeptByTheServerForItsProfile() async throws {
        let link = try await Self.joined.value
        let people = try #require(ways.people(on: link))
        let list = try #require(ways.list(on: link))
        let stage = try #require(Stage.here)
        let id = "stage-\(UUID().uuidString.prefix(8))"
        try await people.keep(Profile(id: id, name: "Dana \(id.suffix(4))", colour: 4))
        // Nothing is on her list yet, and that is everything there is.
        let nothing = try await list.changed(since: nil, of: id)
        #expect(nothing.lines.isEmpty && nothing.whole)

        let began = Date()
        try await list.tell([ListLine(titleID: Self.film, kind: .film, state: .on, at: began.addingTimeInterval(-90)),
                             ListLine(titleID: Self.series, kind: .series, state: .on, at: began.addingTimeInterval(-30))], of: id)
        let all = try await list.changed(since: nil, of: id)
        #expect(all.whole && all.lines.map(\.titleID) == [Self.film, Self.series] && all.lines.map(\.kind) == [.film, .series])
        #expect(all.lines.allSatisfy { $0.state == .on })
        // How long ago went there and came back, by two clocks, in whole seconds.
        #expect(abs(try #require(all.lines.first).at.timeIntervalSince(began.addingTimeInterval(-90))) < 5)
        // A look where nothing changed is answered with nothing, and the same mark.
        let none = try await list.changed(since: all.mark, of: id)
        #expect(none.lines.isEmpty && !none.whole && none.mark == all.mark)

        // What is said late takes nothing newer away; a later word stands.
        try await list.tell([ListLine(titleID: Self.film, kind: .film, state: .off, at: began.addingTimeInterval(-3600))], of: id)
        #expect(try await list.changed(since: all.mark, of: id).lines.isEmpty)
        #expect(try await stage.people().contains("2 titles on its list"))
        try await list.tell([ListLine(titleID: Self.film, kind: .film, state: .off, at: Date())], of: id)
        let later = try await list.changed(since: all.mark, of: id)
        #expect(later.lines.map(\.state) == [.off] && later.lines.map(\.titleID) == [Self.film] && !later.whole && later.mark != all.mark)

        // The owner's page says how many, and never which.
        let page = try await stage.people()
        #expect(page.contains("1 title on its list") && !page.contains(Self.film) && !page.contains(Self.series))

        // A mark the server does not know is answered with everything.
        let unknown = try await list.changed(since: "ffffffffffffffff-1", of: id)
        #expect(unknown.whole && unknown.lines.count == 2)
        await #expect(throws: StandingRefusal.noSuchProfile) { _ = try await list.changed(since: nil, of: id + "-x") }
        // A profile that is taken out takes its list, and one made again under its id begins with none.
        try await people.remove(id)
        await #expect(throws: StandingRefusal.noSuchProfile) { try await list.tell([ListLine(titleID: Self.film, kind: .film, state: .on, at: Date())], of: id) }
        try await people.keep(Profile(id: id, name: "Dana \(id.suffix(4))", colour: 4))
        #expect(try await list.changed(since: nil, of: id).lines.isEmpty)
        try await people.remove(id)
    }

    /// What somebody chose is kept by the server for every device that
    /// asks, each choice by itself; a track's own name comes back as it
    /// was said; and what is cleared takes the tracks, and nothing else.
    @Test func whatAProfileChoseIsKeptByTheServerEachByItself() async throws {
        let link = try await Self.joined.value
        let people = try #require(ways.people(on: link))
        let choices = try #require(ways.choices(on: link))
        let stage = try #require(Stage.here)
        let id = "stage-\(UUID().uuidString.prefix(8))"
        try await people.keep(Profile(id: id, name: "Radu \(id.suffix(4))", colour: 5))
        let nothing = try await choices.changed(since: nil, of: id)
        #expect(nothing.choices.isEmpty && nothing.whole)

        let began = Date()
        let large = SubtitleLook(size: .large, hasBackground: true)
        let commentary = TrackChoice(audio: TrackWish(language: "en", name: "Comentariu & more", channels: 6), subtitles: .off)
        let forced = TrackChoice(subtitles: .track(TrackWish(language: "pt-br", name: "Signs", isForced: true, isForHardOfHearing: true)))
        try await choices.tell(Choices(subtitles: .init(.language("ro"), at: began.addingTimeInterval(-600)), look: .init(large, at: began.addingTimeInterval(-600)),
                                       skipsIntros: .init(true, at: began.addingTimeInterval(-600)),
                                       tracks: [KeptTrackChoice(titleID: Self.film, choice: commentary, at: began.addingTimeInterval(-90)),
                                                KeptTrackChoice(titleID: Self.series, choice: forced, at: began.addingTimeInterval(-30))]), of: id)
        let all = try await choices.changed(since: nil, of: id)
        #expect(all.whole && all.choices.subtitles?.value == .language("ro") && all.choices.look?.value == large && all.choices.skipsIntros?.value == true)
        #expect(all.choices.tracks.map(\.titleID) == [Self.film, Self.series] && all.choices.tracks.map(\.choice) == [commentary, forced])
        #expect(abs(try #require(all.choices.tracks.first).at.timeIntervalSince(began.addingTimeInterval(-90))) < 5 && all.choices.cleared == nil)
        let none = try await choices.changed(since: all.mark, of: id)
        #expect(none.choices.isEmpty && !none.whole && none.mark == all.mark)

        // A size chosen later does not undo the language, though it is
        // said with an older language; and what is said late changes nothing.
        try await choices.tell(Choices(subtitles: .init(.off, at: began.addingTimeInterval(-3600)), look: .init(SubtitleLook(size: .small), at: Date())), of: id)
        let later = try await choices.changed(since: all.mark, of: id)
        #expect(later.choices.look?.value == SubtitleLook(size: .small) && later.choices.subtitles == nil && later.choices.tracks.isEmpty && !later.whole)
        #expect(try await choices.changed(since: nil, of: id).choices.subtitles?.value == .language("ro"))

        // Cleared a minute ago: the film's tracks go, the series' were
        // chosen after it and stay, and so does everything else.
        try await choices.tell(Choices(cleared: began.addingTimeInterval(-60)), of: id)
        let cleared = try await choices.changed(since: later.mark, of: id)
        #expect(cleared.choices.cleared != nil && cleared.choices.tracks.isEmpty && cleared.choices.look == nil)
        let left = try await choices.changed(since: nil, of: id)
        #expect(left.choices.tracks.map(\.titleID) == [Self.series] && left.choices.look?.value == SubtitleLook(size: .small) && left.choices.skipsIntros?.value == true)
        // A device that had not heard brings nothing back.
        try await choices.tell(Choices(tracks: [KeptTrackChoice(titleID: Self.film, choice: commentary, at: began.addingTimeInterval(-90))]), of: id)
        #expect(try await choices.changed(since: nil, of: id).choices.tracks.map(\.titleID) == [Self.series])

        // The owner's page has nothing of it: no title, and no track's name.
        let page = try await stage.people()
        #expect(!page.contains(Self.film) && !page.contains(Self.series) && !page.contains("Comentariu") && !page.contains("Signs"))

        await #expect(throws: StandingRefusal.noSuchProfile) { _ = try await choices.changed(since: nil, of: id + "-x") }
        // A profile that is taken out takes what it chose.
        try await people.remove(id)
        await #expect(throws: StandingRefusal.noSuchProfile) { try await choices.tell(Choices(cleared: Date()), of: id) }
        try await people.keep(Profile(id: id, name: "Radu \(id.suffix(4))", colour: 5))
        #expect(try await choices.changed(since: nil, of: id).choices.isEmpty)
        try await people.remove(id)
    }
}

/// What the kit itself never sends, said to a real server to see it
/// refused.
private enum EcranStageProbe {
    /// More than are taken at once: the kit refuses it before the server
    /// is asked, as the server would.
    static func tellMoreThanAtOnce(_ standings: any StandingKeeping, of profile: String) async throws {
        let many = (1...(standings.atOnce + 1)).map {
            Standing(playable: .episode(seriesID: "tt0108778", season: 1, number: $0), state: .watched(duration: nil), at: Date())
        }
        try await standings.tell(many, of: profile)
    }
}
