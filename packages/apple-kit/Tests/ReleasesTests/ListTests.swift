import Foundation
import Testing
@testable import Releases

@Test func aVersionIsReadAndOrderedAsTheVectorsSay() throws {
    let vectors = try ReleaseVectors.read().versions
    #expect(vectors.ordered.count >= 15 && vectors.refused.count >= 30)
    let order = vectors.ordered.compactMap { ReleaseVersion($0) }
    #expect(order.map(\.description) == vectors.ordered)
    for (i, one) in order.enumerated() {
        for (j, other) in order.enumerated() {
            #expect(one.isAfter(other) == (i > j), "\(one) after \(other)")
        }
    }
    for written in vectors.refused {
        #expect(ReleaseVersion(written) == nil, "\(written.debugDescription) is read")
    }
    // The kind is the shape, and nothing else says it.
    #expect(ReleaseVersion("0.1.0")?.kind == .stable)
    #expect(ReleaseVersion("0.1.0-beta.3")?.kind == .beta)
    #expect(ReleaseVersion("0.0.0")?.isNone == true)
    #expect(ReleaseVersion("0.0.1")?.isNone == false)
}

@Test func aListIsReadAsTheVectorsSayAndWrittenOneWay() throws {
    let vectors = try ReleaseVectors.read()
    #expect(vectors.lists.read.count >= 4 && vectors.lists.refused.count >= 40)
    for one in vectors.lists.read {
        guard let release = Release(Data(one.text.utf8)) else {
            Issue.record("\(one.what): not read")
            continue
        }
        #expect(release.version.description == one.version, "\(one.what)")
        #expect(release.day == one.day, "\(one.what)")
        #expect(release.safe.description == one.safe, "\(one.what)")
        #expect(release.files == one.files.map { ReleaseFile(name: $0.name, size: $0.size, sha256: $0.sha256) }, "\(one.what)")
    }
    for one in vectors.lists.refused {
        #expect(Release(Data(one.text.utf8)) == nil, "\(one.what) is read")
    }
    // Bytes that are no text at all.
    #expect(Release(Data([0xFF, 0xFE, 0x0A])) == nil)
}

@Test func whatTheFeedGivesIsTakenApartAsTheVectorsSay() throws {
    let vectors = try ReleaseVectors.read().feed
    #expect(vectors.split.count >= 1 && vectors.refused.count >= 5)
    for one in vectors.split {
        let parts = Release.split(Data(one.answer.utf8))
        #expect(parts?.list == Data(one.list.utf8), "\(one.what)")
        #expect(parts?.signature == Data(one.signature.utf8), "\(one.what)")
    }
    for one in vectors.refused {
        #expect(Release.split(Data(one.answer.utf8)) == nil, "\(one.what) is taken apart")
    }
}

@Test func whatIsMadeOfTheListsThatAreHeldIsWhatTheVectorsSay() throws {
    let cases = try ReleaseVectors.read().hearing.cases
    #expect(cases.count >= 13)
    func list(_ given: ReleaseVectors.Hearing.List?) throws -> HeldRelease {
        guard let given else { return .none }
        return HeldRelease(version: try #require(ReleaseVersion(given.version)), safe: try #require(ReleaseVersion(given.safe)))
    }
    for one in cases {
        let updates = Updates(own: try #require(ReleaseVersion(one.own)), check: try #require(UpdateCheck(rawValue: one.check)), channel: try #require(UpdateChannel(rawValue: one.channel)))
        let heard = updates.hearing(stable: try list(one.stable), beta: try list(one.beta))
        #expect(heard.newest.description == one.newest, "\(one.what)")
        #expect(heard.isUnsafe == one.unsafe, "\(one.what)")
        #expect(heard.mends.description == one.mends, "\(one.what)")
        #expect(heard.tells == one.tells, "\(one.what)")
        #expect(heard.told?.description == one.told, "\(one.what)")
    }
}

@Test func anAppThatIsNoReleaseAsksNobodyAndTheNewestBetaIsAskedForByWhoRunsOne() throws {
    let stable = try #require(ReleaseVersion("0.1.0")), beta = try #require(ReleaseVersion("0.1.0-beta.2"))
    #expect(!Updates(own: .none, check: .all, channel: .beta).asks)
    #expect(!Updates(own: .none, check: .all, channel: .beta).couldAsk)
    #expect(!Updates(own: stable, check: .off, channel: .stable).asks)
    #expect(Updates(own: stable, check: .off, channel: .stable).couldAsk)
    #expect(Updates(own: stable, check: .all, channel: .beta).asksBeta)
    #expect(Updates(own: beta, check: .security, channel: .stable).asksBeta)
    #expect(!Updates(own: stable, check: .all, channel: .stable).asksBeta)
    #expect(!Updates(own: beta, check: .off, channel: .beta).asksBeta)
}

@Test func theFileToBeHadIsThatOfTheVersionToldOfAndOnlyWhereSomethingInstalls() throws {
    let own = try #require(ReleaseVersion("0.1.0"))
    let image = ReleaseFile(name: "ecran-0.2.0-macos.dmg", size: 1, sha256: String(repeating: "a", count: 64))
    let later = ReleaseFile(name: "ecran-0.3.0-beta.1-macos.dmg", size: 1, sha256: String(repeating: "b", count: 64))
    let stable = HeldRelease(version: try #require(ReleaseVersion("0.2.0")), safe: own, file: image)
    let beta = HeldRelease(version: try #require(ReleaseVersion("0.3.0-beta.1")), safe: own, file: later)
    #expect(Updates(own: own, check: .all, channel: .stable, installs: true).hearing(stable: stable, beta: beta).file == image)
    #expect(Updates(own: own, check: .all, channel: .beta, installs: true).hearing(stable: stable, beta: beta).file == later)
    #expect(Updates(own: own, check: .all, channel: .stable).hearing(stable: stable, beta: beta).file == nil)
    #expect(Updates(own: own, check: .security, channel: .stable, installs: true).hearing(stable: stable, beta: beta).file == nil)
    #expect(Updates(own: own, check: .off, channel: .stable, installs: true).hearing(stable: stable, beta: beta).file == nil)
}
