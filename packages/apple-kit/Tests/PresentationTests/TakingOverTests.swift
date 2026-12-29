import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

@Suite struct TakingOverTests {
    private final class Source: HandoverSource, @unchecked Sendable {
        private let lock = NSLock()
        private var kept: Handover?
        private var removals = 0

        init(_ left: Handover?) { kept = left }

        func left() -> Handover? { lock.withLock { kept } }

        func remove() {
            lock.withLock {
                kept = nil
                removals += 1
            }
        }

        var removed: Int { lock.withLock { removals } }
    }

    private final class Keep: HandoverKeep, @unchecked Sendable {
        private let lock = NSLock()
        private var wasTaken: Bool
        private var got: [Handover] = []
        private let readable: Bool
        private let empty: Bool

        init(taken: Bool = false, readable: Bool = true, holdsNothing: Bool = true) {
            wasTaken = taken
            self.readable = readable
            empty = holdsNothing
        }

        var taken: Bool { lock.withLock { wasTaken } }
        var holdsNothing: Bool { lock.withLock { empty && got.isEmpty } }

        func take(_ handover: Handover) -> HandoverCount? {
            guard readable else { return nil }
            return lock.withLock {
                wasTaken = true
                got.append(handover)
                return HandoverCount(preferences: 7, secrets: handover.secrets.count)
            }
        }

        var all: [Handover] { lock.withLock { got } }
    }

    private let left = Handover(preferences: Data("preferences".utf8), secrets: ["server": Data("link".utf8), "sharing": Data("account".utf8)])
    private let ownLink = ServerLink(host: "server.test", kept: "a made-up way back to server.test")

    @Test func anAppNobodySetUpTakesWhatWasLeft() {
        let source = Source(left), keep = Keep(), log = RecordingLog()
        let outcome = TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(), log: log)
        #expect(outcome == .took(HandoverCount(preferences: 7, secrets: 2)))
        #expect(keep.all == [left])
        #expect(keep.taken)
        // Still there: it goes at the start after this one.
        #expect(source.removed == 0)
        #expect(log.lines == ["handover: took 7 preference(s) and 2 of 2 credential(s) from the app before"])
    }

    @Test func theStartAfterRemovesTheCopyAndTakesNothing() {
        let source = Source(left), keep = Keep(), log = RecordingLog()
        TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(), log: log)
        // By now the link that was taken is this app's own.
        let second = TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(holding: ownLink), log: log)
        #expect(second == .takenBefore)
        #expect(keep.all.count == 1)
        #expect(source.removed == 1)
        #expect(source.left() == nil)
        // And the one after that finds nothing to remove.
        #expect(TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(holding: ownLink), log: log) == .takenBefore)
        #expect(source.removed == 1)
    }

    @Test func theLinkWithoutAnyPreferenceIsAStartThatWasCutShortAndTakesAgain() {
        // The credential was kept, the preferences never reached the disk.
        let source = Source(left), keep = Keep(), log = RecordingLog()
        let outcome = TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(holding: ownLink), log: log)
        #expect(outcome == .took(HandoverCount(preferences: 7, secrets: 2)))
        #expect(keep.all == [left])
    }

    @Test func aFreshAppThatAlreadyKeptSomethingStillTakesWhileItHasNoLink() {
        let source = Source(left), keep = Keep(holdsNothing: false), log = RecordingLog()
        #expect(TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(), log: log) == .took(HandoverCount(preferences: 7, secrets: 2)))
    }

    @Test func anAppWithAServerOfItsOwnTakesNothing() {
        let source = Source(left), keep = Keep(holdsNothing: false), log = RecordingLog()
        let outcome = TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(holding: ownLink), log: log)
        #expect(outcome == .hasItsOwn)
        #expect(keep.all.isEmpty)
        #expect(!keep.taken)
        #expect(source.left() == left)
    }

    @Test func whereNothingWasLeftNothingIsTakenAndALaterStartStillMay() {
        let source = Source(nil), keep = Keep(), log = RecordingLog()
        #expect(TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(), log: log) == .nothingLeft)
        #expect(!keep.taken)
    }

    @Test func whatCannotBeReadStaysWhereItIs() {
        let source = Source(left), keep = Keep(readable: false), log = RecordingLog()
        #expect(TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(), log: log) == .unreadable)
        #expect(!keep.taken)
        #expect(source.left() == left)
        #expect(source.removed == 0)
    }

    @Test func theLogNamesNoPreferenceAndNoCredential() {
        let source = Source(left), keep = Keep(), log = RecordingLog()
        TakingOver.run(source: source, keep: keep, link: MemoryServerLinkStore(), log: log)
        for line in log.lines {
            #expect(!line.contains("server"))
            #expect(!line.contains("link\""))
            #expect(!line.contains("account"))
        }
    }
}
