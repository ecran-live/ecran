import Domain

struct EnglishBrowse: BrowsePhrases {
    let device: EnglishDevice

    let continueWatching = "Continue watching"
    func continueWatching(for viewer: String) -> String { "Continue watching for \(viewer)" }
    let myList = "My List"
    let myCollection = "My collection"
    func list(of viewer: String) -> String { "\(viewer)\u{2019}s List" }
    let hereNow = "Here now"
    func hereNow(for viewer: String) -> String { "Here now for \(viewer)" }
    let notHereYet = "Not here yet"
    let seeAll = "See all"

    func heading(_ shelf: ShelfHeading) -> String {
        switch shelf {
        case .popular(let kind): return "Popular \(noun(kind))"
        case .new(let kind): return "New \(noun(kind))"
        case .topRated(let kind): return "Top rated \(noun(kind))"
        case .genre("Family", .films): return "Films for the family"
        case .genre(let genre, let kind): return "\(genre) \(noun(kind))"
        case .popularHere: return "Popular"
        case .newThisYear: return "New this year"
        case .topRatedHere: return "Top rated"
        case .genreHere(let genre): return genre
        case .popularAnime(let kind): return "Popular anime \(noun(kind))"
        case .topRatedAnime(let kind): return "Top rated anime \(noun(kind))"
        case .animeGenre(let genre): return "\(genre) anime"
        case .trendingThisWeek(let kind): return "Trending \(noun(kind)) this week"
        case .service(let chart): return ServiceNames.name(of: chart)
        case .trending(let kind, let chart): return "Trending \(noun(kind)) on \(ServiceNames.name(of: chart))"
        case .becauseYouWatched(let name): return "Because you watched \(name)"
        }
    }

    let services = "Streaming services"
    func service(_ chart: Chart) -> String { ServiceNames.name(of: chart) }
    let trendingNow = "Trending series and films"
    func serviceTile(_ name: String) -> String { "\(name), what is trending there" }
    let watchedTitles = "Watched"
    func watched(by viewer: String) -> String { "Watched by \(viewer)" }
    var finishedOnThisDevice: String { "Finished on \(device.this)" }
    let watchedTile = "Watched, the films and series finished here"
    let nothingFinishedYet = "Nothing finished yet"
    let whatIsKeptAsWatched = "A film played to its credits is kept here, and a series once its last episode was watched."

    func genre(_ name: String) -> String { name }

    private func noun(_ kind: ShelfHeading.Kind) -> String {
        kind == .series ? "series" : "films"
    }

    func next(_ place: String) -> String { "Next: \(place)" }
    let newEpisode = "New episode"
    func newEpisode(_ place: String) -> String { "New episode · \(place)" }
    func continueCard(_ name: String, _ caption: String) -> String { "Continue \(name), \(caption)" }
    func picture(of viewer: String) -> String { "The picture of \(viewer)" }

    let goToItsPage = "Go to its page"
    let removeFromThisRow = "Remove from this row"
    let addToMyList = "Add to My List"
    let removeFromMyList = "Remove from My List"
    let onMyList = "On My List"

    let catalogueNotReached = "The catalogue could not be reached"
    let catalogueHasNothing = "The catalogue has nothing to show."
}
