import Domain

struct RomanianBrowse: BrowsePhrases {
    let device: RomanianDevice

    let continueWatching = "Continuă vizionarea"
    func continueWatching(for viewer: String) -> String { "Continuă vizionarea, \(viewer)" }
    let myList = "Lista mea"
    let myCollection = "Colecția mea"
    func list(of viewer: String) -> String { "Lista lui \(viewer)" }
    let hereNow = "Au apărut"
    func hereNow(for viewer: String) -> String { "Au apărut, \(viewer)" }
    let notHereYet = "Încă nu e aici"
    let seeAll = "Vezi tot"

    func heading(_ shelf: ShelfHeading) -> String {
        switch shelf {
        case .popular(let kind): return "\(noun(kind)) populare"
        case .new(let kind): return "\(noun(kind)) noi"
        case .topRated(let kind): return "Cele mai apreciate \(noun(kind).lowercased())"
        case .genre(let genre, let kind): return "\(noun(kind)) \(RomanianGenres.after(genre))"
        case .popularHere: return "Populare"
        case .newThisYear: return "Noi anul acesta"
        case .topRatedHere: return "Cele mai apreciate"
        case .genreHere(let genre): return RomanianGenres.alone(genre)
        case .popularAnime(let kind): return "\(noun(kind)) anime populare"
        case .topRatedAnime(let kind): return "Cele mai apreciate \(noun(kind).lowercased()) anime"
        case .animeGenre(let genre): return "Anime \(RomanianGenres.after(genre))"
        case .trendingThisWeek(let kind): return "\(noun(kind)) în tendințe săptămâna aceasta"
        case .service(let chart): return ServiceNames.name(of: chart)
        case .trending(let kind, let chart): return "\(noun(kind)) în tendințe pe \(ServiceNames.name(of: chart))"
        case .becauseYouWatched(let name): return "Pentru că ai vizionat \(name)"
        }
    }

    let services = "Servicii de streaming"
    func service(_ chart: Chart) -> String { ServiceNames.name(of: chart) }
    let trendingNow = "Seriale și filme în tendințe"
    func serviceTile(_ name: String) -> String { "\(name), ce este în tendințe acolo" }
    let watchedTitles = "Văzute"
    func watched(by viewer: String) -> String { "Văzute de \(viewer)" }
    var finishedOnThisDevice: String { "Terminate pe \(device.acest)" }
    let watchedTile = "Văzute, filmele și serialele terminate aici"
    let nothingFinishedYet = "Încă nimic terminat"
    let whatIsKeptAsWatched = "Un film văzut până la generic rămâne aici, la fel și un serial după ce ultimul lui episod a fost văzut."

    func genre(_ name: String) -> String { RomanianGenres.tag(name) }

    private func noun(_ kind: ShelfHeading.Kind) -> String {
        kind == .series ? "Seriale" : "Filme"
    }

    func next(_ place: String) -> String { "Urmează: \(place)" }
    let newEpisode = "Episod nou"
    func newEpisode(_ place: String) -> String { "Episod nou · \(place)" }
    func continueCard(_ name: String, _ caption: String) -> String { "Continuă \(name), \(caption)" }
    func picture(of viewer: String) -> String { "Poza lui \(viewer)" }

    let goToItsPage = "Deschide pagina"
    let removeFromThisRow = "Elimină din acest rând"
    let addToMyList = "Adaugă în Lista mea"
    let removeFromMyList = "Elimină din Lista mea"
    let onMyList = "În Lista mea"

    let catalogueNotReached = "Catalogul nu a putut fi accesat"
    let catalogueHasNothing = "Catalogul nu are nimic de arătat."
}
