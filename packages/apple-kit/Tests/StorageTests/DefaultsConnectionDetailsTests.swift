import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsConnectionDetailsTests {
    @Test func shownWhereNothingWasChosenAndAChoiceIsKept() throws {
        let name = "connection-details-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = DefaultsConnectionDetails(defaults: defaults)
        #expect(store.shows())
        store.keep(false)
        #expect(!DefaultsConnectionDetails(defaults: defaults).shows())
        store.keep(true)
        #expect(DefaultsConnectionDetails(defaults: defaults).shows())
    }
}
