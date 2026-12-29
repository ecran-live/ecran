import Foundation
@testable import Networking
import Testing
import TestSupport

@Suite struct CachingHTTPClientTests {
    private let url = URL(string: "https://catalogue.test/catalog/series/top.json")!

    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var ahead: TimeInterval = 0
        func advance(_ seconds: TimeInterval) { lock.withLock { ahead += seconds } }
        var now: Date { lock.withLock { Date().addingTimeInterval(ahead) } }
    }

    private func withDirectory(_ body: (URL) async throws -> Void) async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("http-cache-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try await body(directory)
    }

    @Test func aFreshAnswerIsGivenFromDiskWithoutAsking() async throws {
        try await withDirectory { directory in
            let base = StubHTTPClient([url.absoluteString: .body("one")])
            let client = CachingHTTPClient(base: base, directory: directory, freshFor: 3600)
            let first = try await client.get(url, timeout: 5)
            let again = try await client.get(url, timeout: 5)
            #expect(first == Data("one".utf8) && again == Data("one".utf8))
            #expect(base.requests.count == 1)
            // Another client over the same directory: another launch.
            let later = CachingHTTPClient(base: StubHTTPClient(), directory: directory, freshFor: 3600)
            let laterAnswerone = try await later.get(url, timeout: 5)
            #expect(laterAnswerone == Data("one".utf8))
        }
    }

    @Test func anOldAnswerIsAskedForAgain() async throws {
        try await withDirectory { directory in
            let clock = Clock()
            let first = CachingHTTPClient(base: StubHTTPClient([url.absoluteString: .body("one")]), directory: directory,
                                          freshFor: 3600) { clock.now }
            _ = try await first.get(url, timeout: 5)
            clock.advance(7200)
            let base = StubHTTPClient([url.absoluteString: .body("two")])
            let second = CachingHTTPClient(base: base, directory: directory, freshFor: 3600) { clock.now }
            let secondAnswertwo = try await second.get(url, timeout: 5)
            #expect(secondAnswertwo == Data("two".utf8))
            #expect(base.requests.count == 1)
        }
    }

    @Test func whenAskingFailsTheOldAnswerIsGiven() async throws {
        try await withDirectory { directory in
            let clock = Clock()
            let first = CachingHTTPClient(base: StubHTTPClient([url.absoluteString: .body("one")]), directory: directory,
                                          freshFor: 3600) { clock.now }
            _ = try await first.get(url, timeout: 5)
            clock.advance(7200)
            let dead = StubHTTPClient([url.absoluteString: .failure(.timedOut(seconds: 5))])
            let second = CachingHTTPClient(base: dead, directory: directory, freshFor: 3600) { clock.now }
            let secondAnswerone = try await second.get(url, timeout: 5)
            #expect(secondAnswerone == Data("one".utf8))
            #expect(dead.requests.count == 1)
        }
    }

    @Test func withNothingKeptAFailureIsTheFailure() async throws {
        try await withDirectory { directory in
            let dead = StubHTTPClient([url.absoluteString: .failure(.timedOut(seconds: 5))])
            let client = CachingHTTPClient(base: dead, directory: directory, freshFor: 3600)
            await #expect(throws: HTTPError.timedOut(seconds: 5)) { try await client.get(url, timeout: 5) }
        }
    }

    // MARK: an old answer given at once

    @Test func anOldAnswerIsGivenAtOnceAndANewerOneIsAskedForBehindIt() async throws {
        try await withDirectory { directory in
            let clock = Clock()
            let first = CachingHTTPClient(base: StubHTTPClient([url.absoluteString: .body("one")]), directory: directory,
                                          freshFor: 3600, givenOldFor: 86400) { clock.now }
            _ = try await first.get(url, timeout: 5)
            clock.advance(7200)
            let base = StubHTTPClient([url.absoluteString: .body("two")])
            let second = CachingHTTPClient(base: base, directory: directory, freshFor: 3600, givenOldFor: 86400) { clock.now }
            // The old one, without a wait; the newer one is there for the next ask, which asks nobody.
            let atOnce = try await second.get(url, timeout: 5)
            #expect(atOnce == Data("one".utf8))
            await second.asksBehindAreOver()
            #expect(base.requests.count == 1)
            let next = try await second.get(url, timeout: 5)
            #expect(next == Data("two".utf8))
            #expect(base.requests.count == 1)
        }
    }

    @Test func anAnswerPastItsDayIsWaitedForAsBefore() async throws {
        try await withDirectory { directory in
            let clock = Clock()
            let first = CachingHTTPClient(base: StubHTTPClient([url.absoluteString: .body("one")]), directory: directory,
                                          freshFor: 3600, givenOldFor: 86400) { clock.now }
            _ = try await first.get(url, timeout: 5)
            clock.advance(2 * 86400)
            let base = StubHTTPClient([url.absoluteString: .body("two")])
            let second = CachingHTTPClient(base: base, directory: directory, freshFor: 3600, givenOldFor: 86400) { clock.now }
            let waitedFor = try await second.get(url, timeout: 5)
            #expect(waitedFor == Data("two".utf8))
            // And where that fails, the old one all the same.
            clock.advance(2 * 86400)
            let dead = CachingHTTPClient(base: StubHTTPClient([url.absoluteString: .failure(.timedOut(seconds: 5))]),
                                         directory: directory, freshFor: 3600, givenOldFor: 86400) { clock.now }
            let fallenBackOn = try await dead.get(url, timeout: 5)
            #expect(fallenBackOn == Data("two".utf8))
        }
    }

    @Test func anAskBehindThatFailsLeavesTheOldAnswerAndTheNextLookAsksAgain() async throws {
        try await withDirectory { directory in
            let clock = Clock()
            let first = CachingHTTPClient(base: StubHTTPClient([url.absoluteString: .body("one")]), directory: directory,
                                          freshFor: 3600, givenOldFor: 86400) { clock.now }
            _ = try await first.get(url, timeout: 5)
            clock.advance(7200)
            let dead = StubHTTPClient([url.absoluteString: .failure(.timedOut(seconds: 5))])
            let second = CachingHTTPClient(base: dead, directory: directory, freshFor: 3600, givenOldFor: 86400) { clock.now }
            let atOnce = try await second.get(url, timeout: 5)
            await second.asksBehindAreOver()
            let again = try await second.get(url, timeout: 5)
            await second.asksBehindAreOver()
            #expect(atOnce == Data("one".utf8) && again == Data("one".utf8))
            #expect(dead.requests.count == 2)
        }
    }

    @Test func severalLooksAtAnOldAnswerAskForANewerOneOnce() async throws {
        try await withDirectory { directory in
            let clock = Clock()
            let first = CachingHTTPClient(base: StubHTTPClient([url.absoluteString: .body("one")]), directory: directory,
                                          freshFor: 3600, givenOldFor: 86400) { clock.now }
            _ = try await first.get(url, timeout: 5)
            clock.advance(7200)
            let gate = Gate()
            let base = HeldHTTPClient(answer: "two", gate: gate)
            let second = CachingHTTPClient(base: base, directory: directory, freshFor: 3600, givenOldFor: 86400) { clock.now }
            // Three pages share one list: each gets the old one while the one ask is under way.
            for _ in 0..<3 {
                let old = try await second.get(url, timeout: 5)
                #expect(old == Data("one".utf8))
            }
            await gate.open()
            await second.asksBehindAreOver()
            #expect(base.asked == 1)
            let next = try await second.get(url, timeout: 5)
            #expect(next == Data("two".utf8))
        }
    }

    /// Opened once, for whoever waits and whoever comes after.
    private actor Gate {
        private var isOpen = false
        private var waiting: [CheckedContinuation<Void, Never>] = []
        func pass() async {
            if isOpen { return }
            await withCheckedContinuation { waiting.append($0) }
        }
        func open() {
            isOpen = true
            waiting.forEach { $0.resume() }
            waiting = []
        }
    }

    /// A source that answers only once its gate is open.
    private final class HeldHTTPClient: HTTPClient, @unchecked Sendable {
        private let answer: String
        private let gate: Gate
        private let lock = NSLock()
        private var count = 0
        init(answer: String, gate: Gate) {
            self.answer = answer
            self.gate = gate
        }
        var asked: Int { lock.withLock { count } }
        func get(_ url: URL, timeout: TimeInterval) async throws -> Data {
            lock.withLock { count += 1 }
            await gate.pass()
            return Data(answer.utf8)
        }
    }

    @Test func onceOutdatedEveryKeptAnswerIsAskedForAgainAndWaitedForAlsoAtTheNextLaunch() async throws {
        try await withDirectory { directory in
            let clock = Clock()
            let base = StubHTTPClient([url.absoluteString: .body("one")])
            let client = CachingHTTPClient(base: base, directory: directory, freshFor: 3600, givenOldFor: 86_400) { clock.now }
            _ = try await client.get(url, timeout: 5)
            clock.advance(60)
            client.outdate()
            clock.advance(60)
            // Another client over the same directory: another launch. The answer is two minutes old, and not given.
            let newer = StubHTTPClient([url.absoluteString: .body("two")])
            let later = CachingHTTPClient(base: newer, directory: directory, freshFor: 3600, givenOldFor: 86_400) { clock.now }
            let answer = try await later.get(url, timeout: 5)
            #expect(answer == Data("two".utf8) && newer.requests.count == 1)
            // The newer one is kept as any answer is.
            let again = try await later.get(url, timeout: 5)
            #expect(again == Data("two".utf8) && newer.requests.count == 1)
        }
    }

    @Test func anOutdatedAnswerStillStandsInWhenAskingFails() async throws {
        try await withDirectory { directory in
            let clock = Clock()
            let first = CachingHTTPClient(base: StubHTTPClient([url.absoluteString: .body("one")]), directory: directory, freshFor: 3600) { clock.now }
            _ = try await first.get(url, timeout: 5)
            clock.advance(1)
            first.outdate()
            let down = StubHTTPClient([url.absoluteString: .failure(.unreachable("offline"))])
            let later = CachingHTTPClient(base: down, directory: directory, freshFor: 3600) { clock.now }
            let answer = try await later.get(url, timeout: 5)
            #expect(answer == Data("one".utf8) && down.requests.count == 1)
        }
    }

    @Test func theFileNameSaysNothingOfTheURL() {
        let name = CachingHTTPClient.name(for: URL(string: "https://catalogue.test/meta/series/tt0108778.json")!)
        #expect(!name.contains("tt0108778") && !name.contains("catalogue"))
        #expect(name == CachingHTTPClient.name(for: URL(string: "https://catalogue.test/meta/series/tt0108778.json")!))
        #expect(name != CachingHTTPClient.name(for: URL(string: "https://catalogue.test/meta/series/tt0108779.json")!))
    }
}
