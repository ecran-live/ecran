import Domain

struct RomanianSettings: SettingsPhrases {
    let device: RomanianDevice

    func version(_ number: String) -> String { "Versiunea \(number)" }
    let usesTMDB = "Această aplicație folosește TMDB și API-urile TMDB, dar nu este susținută, certificată sau aprobată în vreun alt fel de TMDB."
    let tvPicture = "Imaginea televizorului"
    let tvDoesNotFollow = "Acest Apple TV este setat să nu potrivească televizorul cu ce se redă, așa că mișcarea dintr-un film poate sacada ușor. Se schimbă din Configurările Apple TV-ului: Video și audio, Potrivire conținut."

    let server = "Server"
    let notConnected = "Neconectat"
    let useAnotherServer = "Folosește alt server"
    let forgetThisServer = "Uită acest server"
    let forgetThisServerQuestion = "Uiți acest server?"
    let forget = "Uită"
    var serverIsForgotten: String { "\(device.acestFirst) uită serverul. Va trebui conectat din nou la el." }
    let manageThisServer = "Administrează acest server…"
    let managedFromOtherDevices = "Acest server se administrează din Ecran pe un Mac, un iPhone sau un iPad."
    let pagesAreEncrypted = "Criptat, legat de cheia acestui server"
    let serverDoesNotAnswer = "Serverul nu răspunde."
    let reloadThePage = "Reîncarcă"
    let doneWithThePages = "Gata"

    let subtitles = "Subtitrare"
    func subtitles(for viewer: String) -> String { "Subtitrare, pentru \(viewer)" }
    let languageSizeAndBackground = "Limbă, mărime și fundal"
    let subtitleLanguage = "Limbă"
    let onByItselfUnlessChosen = "Pornește singură acolo unde fișierul o are, dacă pentru acel film sau serial nu s-a ales altceva."
    let subtitlesOffUnlessChosen = "Oprită, dacă nu se alege în timpul redării"
    func subtitleLanguage(_ name: String) -> String { "Limbă: \(name)" }
    let sizeAndBackground = "Mărime și fundal"
    var inEverythingThatPlays: String { "În tot ce se redă pe \(device.acest)." }
    func inEverythingThatPlays(for viewer: String) -> String { "Pentru \(viewer), în tot ce se redă pe \(device.acest)." }
    let sampleLines = ["Așa va arăta subtitrarea.", "Alege ce se citește bine de pe canapea."]
    var samePanelWhilePlaying: String {
        switch device.kind {
        case .mac: return "În timpul redării, aceleași opțiuni sunt la Subtitrare: în bara playerului și în meniul Redare."
        case .iPhone, .iPad: return "În timpul redării, aceleași opțiuni sunt la Subtitrare, în bara playerului."
        case .appleTV: return "În timpul redării, apasă pe centru și alege Subtitrare pentru aceleași opțiuni."
        }
    }

    let intros = "Intro"
    func intros(for viewer: String) -> String { "Intro, pentru \(viewer)" }
    func intros(skippedByThemselves: Bool) -> String {
        skippedByThemselves ? "Sărit automat, acolo unde fișierul sau serverul știe unde este. Un rezumat așteaptă în continuare \(device.aPress)."
            : "\(device.aPressOnFirst) „Sari peste intro” trece de el. Nimic nu este sărit automat."
    }

    func changeIntros(skippedByThemselves: Bool) -> String {
        skippedByThemselves ? "Nu mai sări automat peste intro" : "Sari automat peste intro"
    }

    var language: String { "Limbă, pe \(device.acest)" }
    var languageOfTheDevice: String { "Limba \(device.acestui), până când alegi una aici." }
    let languageChosen = "Tot ce spune aplicația. Titlurile și descrierile lor rămân cum le are catalogul."
    let waitsForThePlay = "Se poate schimba după ce se termină ce se redă."

    let searchKeyboard = "Tastatura de căutare, pe acest Apple TV"
    func summary(of keyboard: SearchKeyboard) -> String {
        switch keyboard {
        case .qwerty: return "QWERTY, așezată ca tastatura unui calculator."
        case .system: return "Cea a Apple TV-ului, de la A la Z. Un nume îi poate fi și dictat sau scris de pe un iPhone."
        }
    }

    func change(from keyboard: SearchKeyboard) -> String {
        switch keyboard {
        case .qwerty: return "Folosește tastatura Apple TV-ului"
        case .system: return "Folosește tastatura QWERTY"
        }
    }

    let tvMatching = "Cadența televizorului, pe acest Apple TV"
    func tvMatching(matched: Bool) -> String {
        matched ? "Potrivit cu fiecare film: mișcarea este uniformă. Televizorul se întunecă aproximativ trei secunde când pornește un film și când ieși din aplicație."
            : "Nepotrivit: niciun ecran negru când pornește un film. Mișcarea dintr-un film poate sacada ușor."
    }

    func changeTVMatching(matched: Bool) -> String {
        matched ? "Nu mai potrivi televizorul" : "Potrivește televizorul cu fiecare film"
    }

    var stillWatching: String { "Vizionări lungi, pe \(device.acest)" }
    func stillWatching(asks: Bool) -> String {
        asks ? "După trei episoade și o oră și jumătate în care nimeni nu a atins \(device.hands), episodul următor așteaptă și ecranul întreabă dacă se mai uită cineva."
            : "Nu se întreabă nimic: episoadele vin unul după altul până le oprește cineva."
    }

    func changeStillWatching(asks: Bool) -> String {
        asks ? "Nu mai întreba" : "Întreabă dacă se mai uită cineva"
    }

    var mobileData: String { "Date mobile, pe \(device.acest)" }
    func mobileData(plays: Bool) -> String {
        plays ? "Filmele se redau prin date mobile și prin hotspotul altui telefon fără nicio întrebare."
            : "Se întreabă înaintea fiecărui film care s-ar reda prin date mobile sau prin hotspotul altui telefon."
    }

    let playOverMobileData = "Redă prin date mobile"
    let playOverMobileDataQuestion = "Redai prin date mobile?"
    var notOnWiFi: String { "\(device.acestFirst) nu este conectat la Wi-Fi. Un film poate avea câțiva GB." }
    let notNow = "Nu acum"
    let playSo = "Redă"

    let sharing = "Istoric pe alte dispozitive, prin Trakt"
    func sharing(for viewer: String) -> String { "Istoric pe alte dispozitive, prin Trakt, pentru \(viewer)" }
    let sharingNotSetUp = "Această versiune nu a primit o aplicație Trakt proprie, așa că nu există cu ce să te conectezi."
    let sharingSignedOut = "Neconectat. După conectare, Trakt află ce se redă aici, iar ce a fost terminat sau lăsat pe alte dispozitive apare aici."
    func sharingSignedIn(as name: String) -> String {
        (name.isEmpty ? "Conectat." : "Conectat ca \(name).")
            + " Trakt află ce se redă aici, iar ce a fost terminat sau lăsat pe alte dispozitive apare aici."
    }

    let sharingSignIn = "Conectează-te la Trakt"
    let sharingSignOut = "Deconectează-te de la Trakt"
    let sharingRefused = "Conectarea a fost refuzată pe celălalt dispozitiv."
    let sharingCodeRanOut = "Codul a expirat înainte să fie introdus. Conectează-te din nou pentru unul nou."
    let sharingAskingForACode = "Se cere un cod de la Trakt…"
    let sharingOpen = "Pe un telefon sau pe un calculator, deschide"
    let sharingEnterThisCode = "și introdu acest cod"
    let sharingOrPointACamera = "Sau îndreaptă camera unui telefon spre aceasta"
    let sharingWaitingForTheCode = "Se așteaptă introducerea codului…"
    let usesTrakt = "Ecran folosește Trakt, dar nu este susținut sau certificat de Trakt."

    var connectionDetails: String { "Detalii despre conexiune, pe \(device.acest)" }
    func connectionDetails(shown: Bool) -> String {
        shown ? "Afișate cât timp se încarcă ceva și împreună cu bara playerului: viteza, cât este în avans, ce se așteaptă."
            : "Ascunse. Ecranul spune în continuare, în cuvinte, ce se așteaptă."
    }

    func changeConnectionDetails(shown: Bool) -> String {
        shown ? "Ascunde detaliile despre conexiune" : "Arată detaliile despre conexiune"
    }

    var onThisDevice: String { "Pe \(device.acest)" }
    func onThisDevice(for viewer: String) -> String { "Pentru \(viewer), pe \(device.acest)" }
    let whatIsRemembered = "Ce s-a vizionat, unde s-a oprit fiecare redare și ce sunet și subtitrare au fost alese."
    let nothingIsRemembered = "Acum nu mai este reținut nimic."
    let clearWhatWasWatched = "Șterge ce s-a vizionat"
    let clearWhatWasWatchedQuestion = "Ștergi ce s-a vizionat?"
    let clear = "Șterge"
    let whatClearingDoes = "Continuă vizionarea se golește, fiecare film și episod începe din nou de la început și fiecare se redă cu sunetul și subtitrarea lui."
    let clearingEmptiesTheHistory = "Se golește și istoricul redărilor, pe toate dispozitivele."
}
