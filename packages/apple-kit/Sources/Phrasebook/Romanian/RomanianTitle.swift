struct RomanianTitle: TitlePhrases {
    func play(resuming: Bool, place: String?) -> String {
        let verb = resuming ? "Reia" : "Redă"
        return place.map { "\(verb) \($0)" } ?? verb
    }

    let watchedItAll = "Ai văzut tot. Din nou de la început."
    let fromTheBeginning = "De la început"
    let myList = "Lista mea"
    let addToMyList = "Adaugă în Lista mea"
    let removeFromMyList = "Elimină din Lista mea"
    let trailer = "Trailer"
    let versions = "Versiuni"

    let tellMeWhenItIsHere = "Anunță-mă când apare"
    let youWillBeTold = "Te anunțăm când apare"
    let stopWaitingForIt = "Nu mai aștepta"
    let notHereYet = "Încă nu e aici."
    let notHereYetYouWillBeTold = "Încă nu e aici. Când apare, va fi primul pe pagina Acasă."

    let moreLikeThis = "Titluri asemănătoare"
    let collection = "Colecție"
    let thisFilm = "Acest film"
    let watched = "Văzut"
    let nextFilm = "Următorul"

    func directors(_ count: Int) -> String { count == 1 ? "Regizor" : "Regizori" }
    func writers(_ count: Int) -> String { count == 1 ? "Scenarist" : "Scenariști" }
    let cast = "Distribuție"
    let released = "Lansat"
    let madeIn = "Produs în"
    let awards = "Premii"
    func with(_ names: String) -> String { "Cu \(names)" }
    func by(_ names: String) -> String { "De \(names)" }

    func season(_ number: Int) -> String { "Sezonul \(number)" }
    let specials = "Episoade speciale"
    func episode(_ number: Int) -> String { "Episodul \(number)" }
    func airs(_ day: String) -> String { "Apare pe \(day)" }
    let chooseAVersion = "Alege o versiune…"
    func episode(_ number: Int, named name: String) -> String { "Episodul \(number), \(name)" }

    let lookingUpTheEpisodes = "Se caută episoadele…"
    let episodesNotListed = "Episoadele nu au putut fi afișate"
    let catalogueListsNoEpisodes = "Catalogul nu are episoade pentru acest serial"

    let gettingTheTrailer = "Se aduce trailerul…"
    let trailerNotPlayed = "Acest trailer nu a putut fi redat"
    func trailerNotGot(of name: String) -> String { "Serverul nu a putut aduce trailerul pentru \(name)." }
    func trailer(quality: String) -> String { "Trailer · \(quality)" }
    func withSubtitles(_ language: String) -> String { ", subtitrare în \(language.lowercased())" }
}
