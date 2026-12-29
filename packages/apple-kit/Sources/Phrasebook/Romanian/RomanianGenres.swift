/// The catalogue's genres in Romanian. The catalogue spells them in
/// English, and a genre it adds later is shown as the catalogue has it.
/// Two are a series' alone, as a server's catalogue files a series:
/// "Action & Adventure" and "Sci-Fi & Fantasy".
enum RomanianGenres {
    /// After "Seriale", "Filme" or "Anime": "Seriale de comedie",
    /// "Filme pentru familie", "Anime SF".
    static func after(_ genre: String) -> String {
        switch genre {
        case "Comedy": return "de comedie"
        case "Drama": return "dramatice"
        case "Crime": return "polițiste"
        case "Sci-Fi": return "SF"
        case "Action": return "de acțiune"
        case "Animation": return "de animație"
        case "Mystery": return "de mister"
        case "Fantasy": return "fantasy"
        case "Documentary": return "documentare"
        case "Family": return "pentru familie"
        case "Thriller": return "thriller"
        case "Adventure": return "de aventură"
        case "Horror": return "de groază"
        case "Romance": return "romantice"
        case "Action & Adventure": return "de acțiune și aventură"
        case "Sci-Fi & Fantasy": return "SF și fantasy"
        default: return genre
        }
    }

    /// One of a title's genres, in the line under its name: "Acțiune,
    /// Dramă, SF".
    static func tag(_ genre: String) -> String {
        switch genre {
        case "Crime": return "Crimă"
        case "Documentary": return "Documentar"
        case "Family": return "Familie"
        case "Romance": return "Romantic"
        case "Biography": return "Biografic"
        case "History": return "Istoric"
        case "Music": return "Muzică"
        case "Musical": return "Musical"
        case "War": return "Război"
        case "Western": return "Western"
        case "Sport": return "Sport"
        case "Short": return "Scurtmetraj"
        case "Reality-TV": return "Reality"
        case "Talk-Show": return "Talk-show"
        case "Game-Show": return "Concurs"
        case "News": return "Știri"
        default: return alone(genre)
        }
    }

    /// As a row's whole heading: "Comedie".
    static func alone(_ genre: String) -> String {
        switch genre {
        case "Comedy": return "Comedie"
        case "Drama": return "Dramă"
        case "Crime": return "Polițiste"
        case "Sci-Fi": return "SF"
        case "Action": return "Acțiune"
        case "Animation": return "Animație"
        case "Mystery": return "Mister"
        case "Fantasy": return "Fantasy"
        case "Documentary": return "Documentare"
        case "Family": return "Pentru familie"
        case "Thriller": return "Thriller"
        case "Adventure": return "Aventură"
        case "Horror": return "Groază"
        case "Romance": return "Romantice"
        case "Action & Adventure": return "Acțiune și aventură"
        case "Sci-Fi & Fantasy": return "SF și fantasy"
        default: return genre
        }
    }
}
