import Presentation

extension AppSection {
    /// The symbol the side bar draws for it.
    var symbol: String {
        switch self {
        case .search: return "magnifyingglass"
        case .home: return "house"
        case .series: return "tv"
        case .films: return "film"
        case .anime: return "sparkles"
        case .settings: return "gearshape"
        case .profiles: return "person.crop.circle"
        }
    }
}
