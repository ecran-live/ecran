@testable import Presentation
import Testing

@Suite struct SearchKeysTests {
    @Test func theRowsAreATypewritersWithTheDigitsOverThem() {
        let rows = SearchKeys.qwerty.map { row in
            String(row.compactMap { key -> Character? in
                if case .character(let character) = key { return character }
                return nil
            })
        }
        #expect(rows == ["1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm"])
        // Every letter and every digit once, and nothing else.
        #expect(Set(rows.joined()) == Set("abcdefghijklmnopqrstuvwxyz0123456789"))
        #expect(rows.joined().count == 36)
    }

    @Test func aKeyTypesItsLetterAndDeleteTakesTheLastAway() {
        var text = ""
        for key in [SearchKey.character("u"), .character("p"), .space, .character("2")] { text = SearchKeys.typed(key, onto: text) }
        #expect(text == "up 2")
        text = SearchKeys.typed(.delete, onto: text)
        #expect(text == "up ")
        text = SearchKeys.typed(.delete, onto: text)
        #expect(text == "up")
        #expect(SearchKeys.typed(.clear, onto: text).isEmpty)
        #expect(SearchKeys.typed(.delete, onto: "").isEmpty)
    }

    @Test func aSpaceGoesAfterALetterOnly() {
        #expect(SearchKeys.typed(.space, onto: "").isEmpty)
        #expect(SearchKeys.typed(.space, onto: "star") == "star ")
        #expect(SearchKeys.typed(.space, onto: "star ") == "star ")
    }

    @Test func nothingIsTypedPastTheLongestName() {
        let full = String(repeating: "a", count: SearchKeys.longest)
        #expect(SearchKeys.typed(.character("b"), onto: full) == full)
        #expect(SearchKeys.typed(.space, onto: full) == full)
        #expect(SearchKeys.typed(.delete, onto: full).count == SearchKeys.longest - 1)
    }
}
