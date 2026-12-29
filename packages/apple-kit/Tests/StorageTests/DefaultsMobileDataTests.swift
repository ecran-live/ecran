import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsMobileDataTests {
    @Test func askedFirstWhereNothingWasChosenAndAChoiceIsKept() throws {
        let name = "mobile-data-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = DefaultsMobileData(defaults: defaults)
        #expect(!store.plays())
        store.keep(true)
        #expect(DefaultsMobileData(defaults: defaults).plays())
        store.keep(false)
        #expect(!DefaultsMobileData(defaults: defaults).plays())
    }
}
