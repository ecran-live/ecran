import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsStillWatchingTests {
    @Test func notAskedWhereNothingWasChosenAndAChoiceIsKept() throws {
        let name = "still-watching-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = DefaultsStillWatching(defaults: defaults)
        #expect(!store.asks())
        store.keep(true)
        #expect(DefaultsStillWatching(defaults: defaults).asks())
        store.keep(false)
        #expect(!DefaultsStillWatching(defaults: defaults).asks())
    }
}
