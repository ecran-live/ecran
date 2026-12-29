import Domain
import Foundation
@testable import Storage
import Testing

@Suite struct DefaultsSearchKeyboardTests {
    @Test func qwertyWhereNothingWasChosenAndAChoiceIsKept() throws {
        let name = "search-keyboard-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = DefaultsSearchKeyboard(defaults: defaults)
        #expect(store.keyboard() == .qwerty)
        store.keep(.system)
        #expect(DefaultsSearchKeyboard(defaults: defaults).keyboard() == .system)
        store.keep(.qwerty)
        #expect(DefaultsSearchKeyboard(defaults: defaults).keyboard() == .qwerty)
    }

    @Test func somethingElseUnderTheKeyIsNothingChosen() throws {
        let name = "search-keyboard-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("dvorak", forKey: DefaultsSearchKeyboard.key)
        #expect(DefaultsSearchKeyboard(defaults: defaults).keyboard() == .qwerty)
    }
}
