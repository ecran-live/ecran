import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsLanguageTests {
    @Test func nothingWhereNobodyChoseAndAChoiceIsKept() throws {
        let name = "language-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = DefaultsLanguage(defaults: defaults)
        #expect(store.language() == nil)
        store.keep(.romanian)
        #expect(DefaultsLanguage(defaults: defaults).language() == .romanian)
        store.keep(.english)
        #expect(DefaultsLanguage(defaults: defaults).language() == .english)
    }

    @Test func somethingElseUnderTheKeyIsNothingChosen() throws {
        let name = "language-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("klingon", forKey: DefaultsLanguage.key)
        #expect(DefaultsLanguage(defaults: defaults).language() == nil)
    }
}
