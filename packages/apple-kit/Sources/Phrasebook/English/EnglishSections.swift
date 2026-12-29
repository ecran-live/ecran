struct EnglishSections: SectionPhrases {
    let search = "Search"
    let home = "Home"
    let series = "Series"
    let films = "Films"
    let anime = "Anime"
    let settings = "Settings"
    let profiles = "Profiles"
    func sideBar(_ section: String) -> String { "Side bar: \(section)" }
    let thisPage = "this page"
}
