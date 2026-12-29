struct RomanianProfiles: ProfilePhrases {
    let device: RomanianDevice

    let whosWatching = "Cine se uită?"
    let watchingNow = "Se uită acum"
    let addProfile = "Adaugă profil"
    let changePictureOrName = "Schimbă poza sau numele"
    let everybodySharesOne = "Acum toată lumea folosește același profil. Adaugă unul și fiecare are propriul rând Continuă vizionarea, propria listă și propriile alegeri de subtitrare."
    var holdToChange: String {
        switch device.kind {
        case .mac: return "Meniul din spatele numelui schimbă poza sau numele celui care se uită ori elimină profilul."
        case .iPhone, .iPad: return "Meniul din spatele pozei celui care se uită îi schimbă poza sau numele ori elimină profilul."
        case .appleTV: return "Ține apăsat pe un profil ca să îi schimbi poza sau numele ori ca să îl elimini."
        }
    }

    func removeQuestion(_ name: String) -> String { "Elimini profilul \(name)?" }
    var whatGoesWithIt: String { "Odată cu el dispare ce reține \(device.acest) pentru acest profil: ce s-a vizionat, unde s-a oprit fiecare redare, lista lui și ce sunet și subtitrare au fost alese." }
    func profile(_ name: String, watchingNow: Bool) -> String {
        watchingNow ? "Profilul \(name), se uită acum" : "Profilul \(name)"
    }

    let newProfile = "Profil nou"
    func edit(_ name: String) -> String { "Modifică \(name)" }
    let picture = "Poză"
    let name = "Nume"
    let orTypeAName = "Sau scrie un nume"
    let save = "Salvează"
    var menuGoesBackWithoutSaving: String { "\(device.back) te duce înapoi fără să salveze." }
    func name(_ name: String, chosen: Bool) -> String { chosen ? "Nume: \(name), ales" : "Nume: \(name)" }
    func picture(_ id: String?, chosen: Bool) -> String {
        let picture = "Poză: \(id ?? "literă")"
        return chosen ? "\(picture), aleasă" : picture
    }

    let whatThisServerKeeps = "Ce păstrează acest server"
    let keepsOfAGuest = "Acest server păstrează numele profilurilor făcute pe dispozitivele tale și, pentru fiecare, ce a urmărit, unde s-a oprit, o listă cu ce a fost redat, când și pe care dintre dispozitivele tale, ce are pe lista sa și sunetul și subtitrările alese. Paginile proprietarului arată numele și câte titluri și redări, niciodată care. Fișierele serverului le țin necriptate."
    let understood = "Am înțeles"

    func holdsAtMost(_ profiles: Int) -> String {
        "\(device.acestFirst) ține cel mult \(RomanianCount.of(profiles, one: "profil", many: "profiluri"))."
    }

    let profileIsGone = "Acel profil nu mai există."
    let needsAName = "Un profil are nevoie de un nume."
    func nameAtMost(_ letters: Int) -> String {
        "Un nume poate avea cel mult \(RomanianCount.of(letters, one: "literă", many: "litere"))."
    }

    func alreadyCalled(_ name: String) -> String { "Există deja un profil numit \(name)." }

    func name(ofPicture id: String) -> String? { Self.names[id] }
    let moreNames = ["Șeful Popcornului", "Căpitanul Canapea", "Maestrul Gustărilor", "Burrito în Pătură", "Șeful Telecomenzii",
                     "Vrăjitorul Pizzei"]

    /// None longer than a name may be (20 letters).
    private static let names = [
        "fox": "Vulpea Isteață", "panda": "Panda Somnoros", "owl": "Bufnița de Noapte", "penguin": "Pinguinul Vesel",
        "cat": "Pisica Șmecheră", "dog": "Cățelul Șef", "lion": "Leul Curajos", "frog": "Broscuța Săltăreață",
        "unicorn": "Unicornul Disco", "octopus": "Căpitanul Caracatiță", "koala": "Koala Pufos", "tiger": "Tigrișorul",
        "monkey": "Maimuțica Poznașă", "bear": "Ursul de Canapea", "rabbit": "Iepurașul Turbo", "dino": "Dino Șeful",
        "robot": "Robotul Cinefil", "alien": "Cadetul Spațial", "rocket": "Pilotul de Rachetă",
    ]
}
