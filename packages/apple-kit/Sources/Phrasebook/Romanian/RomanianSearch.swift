struct RomanianSearch: SearchPhrases {
    let seriesAndFilms = "Seriale și filme"
    let series = "Seriale"
    let films = "Filme"

    let searching = "Se caută…"
    let searchForATitle = "Caută un serial sau un film"
    func typeAtLeast(_ letters: Int) -> String { "Scrie cel puțin \(letters) litere din numele lui." }
    func pickOrType(_ letters: Int) -> String { "Alege un nume sau scrie cel puțin \(letters) litere." }
    let didNotWork = "Căutarea nu a mers"
    func nothingFound(for query: String) -> String { "Nimic găsit pentru „\(query)”" }
    let catalogueListsByName = "Catalogul are titlurile după numele original sau cel în engleză."

    let space = "spațiu"
    let clear = "golește"
    let delete = "șterge"
    let typed = "Scris"
}
