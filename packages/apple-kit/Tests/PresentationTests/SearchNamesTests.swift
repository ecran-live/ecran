import Domain
@testable import Presentation
import Testing

@Suite struct SearchNamesTests {
    private func title(_ name: String, _ kind: Title.Kind = .series) -> Title {
        Title(id: "tt" + String(abs(name.hashValue)), kind: kind, name: name)
    }

    @Test func aNameIsOfferedWhenOneOfItsWordsBeginsWithWhatWasTyped() {
        let found = SearchResults(series: [title("Friends"), title("My Best Friend's Wedding"), title("Boyfriend Material")], films: [])
        #expect(SearchNames.offered(for: "fri", own: [], found: found) == ["Friends", "My Best Friend's Wedding"])
    }

    @Test func capitalsAccentsAndPunctuationArePutAside() {
        let found = SearchResults(series: [title("Star Wars: Maul - Shadow Lord"), title("Pokémon"), title("Spider-Man")], films: [])
        #expect(SearchNames.offered(for: "WARS m", own: [], found: found) == ["Star Wars: Maul - Shadow Lord"])
        #expect(SearchNames.offered(for: "poke", own: [], found: found) == ["Pokémon"])
        #expect(SearchNames.offered(for: "spider m", own: [], found: found) == ["Spider-Man"])
        #expect(SearchNames.plain("  JoJo's  Bizarre Adventure ") == "jojo s bizarre adventure")
    }

    @Test func nothingNearEnoughCounts() {
        let found = SearchResults(series: [title("Friends")], films: [title("Fiends", .film)])
        #expect(SearchNames.offered(for: "frei", own: [], found: found).isEmpty)
        #expect(SearchNames.offered(for: "iends", own: [], found: found).isEmpty)
    }

    @Test func beforeAnythingIsTypedTheViewersOwnAreOffered() {
        let own = [title("Friends"), title("Blade Runner", .film), title(""), title("FRIENDS"), title("Fargo")]
        #expect(SearchNames.offered(for: "", own: own, found: nil) == ["Friends", "Blade Runner", "Fargo"])
        #expect(SearchNames.offered(for: "  ", own: own, found: nil) == ["Friends", "Blade Runner", "Fargo"])
        #expect(SearchNames.offered(for: "", own: [], found: nil).isEmpty)
        let many = (1...9).map { title("Series \($0)") }
        #expect(SearchNames.offered(for: "", own: many, found: nil).count == SearchNames.most)
    }

    @Test func oneLetterNarrowsTheViewersOwnAndTheCatalogueIsNotYetHeard() {
        let own = [title("Friends"), title("Blade Runner", .film), title("The Bear")]
        // Left on the screen from other letters: not offered for one.
        let found = SearchResults(series: [title("Fringe")], films: [title("Frozen", .film)])
        #expect(SearchNames.offered(for: " f ", own: own, found: found) == ["Friends"])
        #expect(SearchNames.offered(for: "b", own: own, found: found) == ["Blade Runner", "The Bear"])
        #expect(SearchNames.offered(for: "x", own: own, found: found).isEmpty)
    }

    @Test func theViewersOwnComeFirstThenASeriesAndAFilmInTurn() {
        let found = SearchResults(series: [title("Star Trek"), title("Star City")],
                                  films: [title("Star Wars", .film), title("Stargate", .film), title("A Star Is Born", .film)])
        let names = SearchNames.offered(for: "star", own: [title("Stardust", .film), title("Friends")], found: found)
        #expect(names == ["Stardust", "Star Trek", "Star Wars", "Star City", "Stargate", "A Star Is Born"])
    }

    @Test func aNameIsOfferedOnceAndNotWhenItIsTypedAlready() {
        let found = SearchResults(series: [title("Fargo")], films: [title("Fargo", .film), title("Fargo 2", .film)])
        #expect(SearchNames.offered(for: "far", own: [title("FARGO")], found: found) == ["FARGO", "Fargo 2"])
        #expect(SearchNames.offered(for: "Fargo", own: [], found: found) == ["Fargo 2"])
    }

    // MARK: what the line shows

    private func shown(_ names: String...) -> [String] {
        SearchNames.shown(names).map(\.shown)
    }

    @Test func aNameThatFitsIsShownWhole() {
        #expect(shown("Friends", "The Big Bang Theory", "Star Wars: The Clone") == ["Friends", "The Big Bang Theory", "Star Wars: The Clone"])
        #expect(shown().isEmpty)
    }

    @Test func aLongNameIsCutAfterTheWordsThatFit() {
        #expect(shown("JoJo's Bizarre Adventure") == ["JoJo's Bizarre…"])
        #expect(shown("How I Met Your Mother") == ["How I Met Your…"])
        #expect(shown("Star Wars: The Clone Wars") == ["Star Wars: The Clone…"])
        // One word that is too long by itself is not cut inside.
        #expect(shown("Supercalifragilisticexpialidocious Now") == ["Supercalifragilisticexpialidocious…"])
    }

    @Test func aCutNeverEndsOnPunctuationOrAJoiningWord() {
        #expect(shown("Star Wars: Maul - Shadow Lord") == ["Star Wars: Maul…"])
        #expect(shown("Only Murders in the Building") == ["Only Murders…"])
        #expect(shown("It's Always Sunny in Philadelphia") == ["It's Always Sunny…"])
    }

    @Test func namesThatWouldReadTheSameKeepWordsUntilTheyDiffer() {
        #expect(shown("Star Wars: Episode IV - A New Hope", "Star Wars: Episode V - The Empire Strikes Back", "Star City")
            == ["Star Wars: Episode IV…", "Star Wars: Episode V…", "Star City"])
        #expect(shown("The Lord of the Rings: The Two Towers", "The Lord of the Rings: The Return of the King")
            == ["The Lord of the Rings: The Two…", "The Lord of the Rings: The Return…"])
        // A name that fits is told from a cut one by the cut's "…" alone.
        #expect(shown("Star Wars", "Star Wars: The Clone Wars") == ["Star Wars", "Star Wars: The Clone…"])
        // Down to the whole of a name, if that is what it takes.
        #expect(shown("The Lord of the Rings: The Two Towers", "The Lord of the Rings: The Two")
            == ["The Lord of the Rings: The Two Towers", "The Lord of the Rings: The Two"])
    }

    @Test func aPressTypesTheWholeName() {
        let offers = SearchNames.shown(["JoJo's Bizarre Adventure", "Friends"])
        #expect(offers.map(\.name) == ["JoJo's Bizarre Adventure", "Friends"])
        #expect(offers.map(\.id) == offers.map(\.name))
    }

    @Test func noMoreThanSixAreOffered() {
        let found = SearchResults(series: (1...9).map { title("Star \($0)") }, films: [])
        #expect(SearchNames.offered(for: "st", own: [], found: found).count == SearchNames.most)
    }
}
