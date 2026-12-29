struct EnglishTitle: TitlePhrases {
    func play(resuming: Bool, place: String?) -> String {
        let verb = resuming ? "Resume" : "Play"
        return place.map { "\(verb) \($0)" } ?? verb
    }

    let watchedItAll = "You have watched it all. From the beginning again."
    let fromTheBeginning = "From the beginning"
    let myList = "My List"
    let addToMyList = "Add to My List"
    let removeFromMyList = "Remove from My List"
    let trailer = "Trailer"
    let versions = "Versions"

    let tellMeWhenItIsHere = "Tell me when it is here"
    let youWillBeTold = "You will be told"
    let stopWaitingForIt = "Stop waiting for it"
    let notHereYet = "Not here yet."
    let notHereYetYouWillBeTold = "Not here yet. When it is, it will be first on Home."

    let moreLikeThis = "More like this"
    let collection = "Collection"
    let thisFilm = "This film"
    let watched = "Watched"
    let nextFilm = "Next"

    func directors(_ count: Int) -> String { count == 1 ? "Director" : "Directors" }
    func writers(_ count: Int) -> String { count == 1 ? "Writer" : "Writers" }
    let cast = "Cast"
    let released = "Released"
    let madeIn = "Made in"
    let awards = "Awards"
    func with(_ names: String) -> String { "With \(names)" }
    func by(_ names: String) -> String { "By \(names)" }

    func season(_ number: Int) -> String { "Season \(number)" }
    let specials = "Specials"
    func episode(_ number: Int) -> String { "Episode \(number)" }
    func airs(_ day: String) -> String { "Airs \(day)" }
    let chooseAVersion = "Choose a version…"
    func episode(_ number: Int, named name: String) -> String { "Episode \(number), \(name)" }

    let lookingUpTheEpisodes = "Looking up the episodes…"
    let episodesNotListed = "The episodes could not be listed"
    let catalogueListsNoEpisodes = "The catalogue lists no episodes for this series"

    let gettingTheTrailer = "Getting the trailer…"
    let trailerNotPlayed = "This trailer could not be played"
    func trailerNotGot(of name: String) -> String { "The server could not get the trailer of \(name)." }
    func trailer(quality: String) -> String { "Trailer · \(quality)" }
    func withSubtitles(_ language: String) -> String { ", \(language) subtitles" }
}
