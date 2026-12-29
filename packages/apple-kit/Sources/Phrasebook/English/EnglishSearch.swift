struct EnglishSearch: SearchPhrases {
    let seriesAndFilms = "Series and films"
    let series = "Series"
    let films = "Films"

    let searching = "Searching…"
    let searchForATitle = "Search for a series or a film"
    func typeAtLeast(_ letters: Int) -> String { "Type at least \(letters) letters of its name." }
    func pickOrType(_ letters: Int) -> String { "Pick a name, or type at least \(letters) letters of one." }
    let didNotWork = "The search did not work"
    func nothingFound(for query: String) -> String { "Nothing found for “\(query)”" }
    let catalogueListsByName = "The catalogue lists titles by their original or English name."

    let space = "space"
    let clear = "clear"
    let delete = "delete"
    let typed = "Typed"
}
