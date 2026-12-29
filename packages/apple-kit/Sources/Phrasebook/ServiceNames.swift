import Domain

/// The streaming services by their own names, which are the same in
/// every language the app speaks.
enum ServiceNames {
    static func name(of chart: Chart) -> String {
        switch chart {
        case .netflix: return "Netflix"
        case .hboMax: return "HBO Max"
        case .disneyPlus: return "Disney+"
        case .primeVideo: return "Prime Video"
        case .appleTVPlus: return "Apple TV+"
        case .paramountPlus: return "Paramount+"
        case .skyShowtime: return "SkyShowtime"
        }
    }
}
