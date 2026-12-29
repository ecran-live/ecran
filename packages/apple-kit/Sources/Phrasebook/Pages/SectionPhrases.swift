/// The app's sections, as the tabs and a browse page's side bar call
/// them.
public protocol SectionPhrases: Sendable {
    var search: String { get }
    var home: String { get }
    var series: String { get }
    var films: String { get }
    var anime: String { get }
    var settings: String { get }
    var profiles: String { get }
    /// Read aloud for an entry of the side bar: "Side bar: Home".
    func sideBar(_ section: String) -> String
    /// Read aloud for the entry of the page that shows.
    var thisPage: String { get }
}
