import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsTVMatchingTests {
    @Test func notMatchedWhereNothingWasChosenAndAChoiceIsKept() throws {
        let name = "tv-matching-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = DefaultsTVMatching(defaults: defaults)
        #expect(!store.matches())
        store.keep(true)
        #expect(DefaultsTVMatching(defaults: defaults).matches())
        store.keep(false)
        #expect(!DefaultsTVMatching(defaults: defaults).matches())
    }
}
