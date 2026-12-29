struct RomanianSections: SectionPhrases {
    let search = "Căutare"
    let home = "Acasă"
    let series = "Seriale"
    let films = "Filme"
    let anime = "Anime"
    let settings = "Setări"
    let profiles = "Profiluri"
    func sideBar(_ section: String) -> String { "Bara laterală: \(section)" }
    let thisPage = "această pagină"
}
