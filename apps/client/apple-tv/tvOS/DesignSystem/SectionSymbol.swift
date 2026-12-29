import Presentation

extension AppSection {
    /// The symbol the tabs and the side bar draw for it.
    var symbol: String {
        switch self {
        case .search: return "magnifyingglass"
        case .home: return "house.fill"
        case .series: return "tv"
        case .films: return "film"
        case .anime: return "sparkles"
        case .settings: return "gearshape"
        case .profiles: return "person.crop.circle.fill"
        }
    }
}
