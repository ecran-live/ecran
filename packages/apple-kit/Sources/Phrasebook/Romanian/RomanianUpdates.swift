import Releases

struct RomanianUpdates: UpdatePhrases {
    let updates = "Actualizări"
    func thisIs(_ version: ReleaseVersion) -> String { "Aceasta este versiunea \(version)\(version.isBeta ? ", o versiune beta" : "")." }
    let noRelease = "Acest Ecran nu este o lansare a proiectului: a fost construit din sursă sau nu l-a semnat nimeni. Nu întreabă pe nimeni dacă a apărut o versiune mai nouă."
    let installerDidNotAnswer = "Programul de instalare din Ecran nu a răspuns: fluxul de actualizări nu este întrebat și nicio versiune mai nouă nu este instalată."

    func isOut(_ version: ReleaseVersion) -> String { "A apărut \(version)" }
    func isOutASecurityFix(_ version: ReleaseVersion) -> String { "A apărut \(version), o remediere de securitate" }
    func isReady(_ version: ReleaseVersion) -> String { "\(version) este gata de instalat" }
    func newerIsOut(_ version: ReleaseVersion, of day: String?) -> String {
        day.map { "A apărut versiunea \(version), din \($0)." } ?? "A apărut versiunea \(version)."
    }

    func hasAFault(_ own: ReleaseVersion, mends: ReleaseVersion) -> String {
        "Versiunea \(own), pe care o rulează acest Mac, are o problemă de securitate. Versiunea \(mends) o remediază."
    }

    let noNewerVersion = "Nu a apărut nicio versiune mai nouă."
    let noSecurityFix = "Nu a apărut nicio remediere de securitate pentru versiunea pe care o rulează acest Mac."
    let installedByHand = "Aici se instalează de mână: Ecran nu poate pune o versiune mai nouă în locul său acolo unde se află. Tras într-un dosar de aplicații pe care îl poți modifica și deschis de acolo, instalează una la un clic."

    func isFetching(_ version: ReleaseVersion) -> String { "Descarcă acum versiunea \(version) din fluxul de actualizări." }
    func fetchesByItself(_ version: ReleaseVersion) -> String { "Descarcă singur versiunea \(version) din fluxul de actualizări." }
    func couldNotFetch(_ version: ReleaseVersion, why: NotFetched, triesAgain: Bool) -> String {
        "Nu a putut descărca versiunea \(version): \(notFetched(why))." + (triesAgain ? " Încearcă din nou în cel mult o oră." : "")
    }

    func fetch(_ version: ReleaseVersion) -> String { "Descarcă versiunea \(version)" }
    func namesNoImage(_ version: ReleaseVersion) -> String {
        "Lista versiunii \(version) nu numește nicio imagine pentru Mac: se instalează așa cum a fost instalată aceasta."
    }

    func isFetched(_ version: ReleaseVersion) -> String {
        "Versiunea \(version) este descărcată și este fișierul pe care îl numește lista semnată a proiectului."
    }

    func installAndRestart(_ version: ReleaseVersion) -> String { "Instalează versiunea \(version) și repornește" }
    let installWaitsForThePlay = "Se poate instala după ce se termină ce se redă."
    let installedWhenQuit = "Se instalează când închizi Ecran."
    let closesToInstall = "Ecran se închide acum și se deschide din nou ca versiunea mai nouă."
    func wasNotInstalled(_ version: ReleaseVersion, why: InstallAnswer) -> String {
        "Versiunea \(version) nu a fost instalată: \(notInstalled(why))."
    }

    func wasNotInstalledAtQuit(_ version: ReleaseVersion, still own: ReleaseVersion, why: InstallAnswer?) -> String {
        let said = why.flatMap { $0 == .waits ? nil : ": \(notInstalled($0))" } ?? ""
        return "Versiunea \(version) urma să fie instalată la închiderea Ecran, iar aceasta este tot versiunea \(own)\(said). Nu se mai încearcă la închidere: butonul o face."
    }

    let checkForUpdates = "Caută actualizări"
    let allReleases = "Toate lansările"
    let securityFixesOnly = "Doar remedierile de securitate"
    let off = "Oprit"
    let channel = "Canal"
    let stable = "Stabil"
    let beta = "Beta"
    let aNewerVersion = "O versiune mai nouă"
    let fetchByItself = "Descarcă singur o versiune mai nouă"
    let installWhenQuit = "Instalează o versiune mai nouă când închizi Ecran"

    let asksNobody = "Ecran nu întreabă pe nimeni dacă a apărut o versiune mai nouă: ai ales să nu afli de niciuna. Nu află nici de o remediere de securitate."
    let isAsking = "Întreabă acum fluxul de actualizări."
    let hasNotAsked = "Nu a întrebat încă fluxul de actualizări. Întreabă o dată pe zi."
    func asked(_ when: String) -> String { "A întrebat fluxul de actualizări \(when). Întreabă o dată pe zi." }
    func learntNothing(_ when: String, why: NotHeard) -> String {
        "A întrebat fluxul de actualizări \(when) și nu a aflat nimic: \(notHeard(why)). Întreabă din nou în cel mult o oră."
    }

    func at(hour: String) -> String { "la \(hour)" }
    func on(day: String, hour: String) -> String { "pe \(day), la \(hour)" }
    let askNow = "Întreabă acum"
    let whatTheFeedSees = "Fluxului de actualizări nu i se spune nimic despre acest Mac, despre cine îl folosește sau despre serverul tău: vede adresa de la care întreabă acest Mac, când, și dacă întreabă și de versiunile beta. Când se descarcă o versiune mai nouă, vede care este aceea."

    func notHeard(_ why: NotHeard) -> String {
        switch why {
        case .notReached: "fluxul de actualizări nu a putut fi contactat sau nu a răspuns la timp"
        case .nothingToGive: "fluxul de actualizări nu are de dat nicio listă a unei lansări"
        case .tooLarge: "fluxul de actualizări a răspuns cu mai mult de \(UpdateFeed.answerMost >> 10) KiB, ceea ce nu este lista unei lansări"
        case .notSigned: "ce a răspuns fluxul de actualizări nu este semnat cu o cheie a proiectului"
        case .noList: "ce a răspuns fluxul de actualizări este semnat, dar nu este lista unei lansări"
        case .otherKind: "fluxul de actualizări a răspuns cu lista unei lansări de alt fel decât cel cerut"
        case .older: "fluxul de actualizări a răspuns cu lista unei versiuni mai vechi decât cea dată înainte"
        }
    }

    func notFetched(_ why: NotFetched) -> String {
        switch why {
        case .notReached: "fluxul de actualizări nu a putut fi contactat sau nu a dat fișierul întreg la timp"
        case .notThere: "fluxul de actualizări nu are fișierul acelei versiuni"
        case .tooLarge: "fișierul acelei versiuni este mai mare de \(UpdateFeed.fileMost >> 20) MiB, iar Ecran nu îl descarcă"
        case .notTheFile: "ce a dat fluxul de actualizări nu este fișierul pe care îl numește lista semnată a proiectului și a fost aruncat"
        case .notKept: "fișierul nu a putut fi păstrat pe acest Mac"
        }
    }

    func notInstalled(_ why: InstallAnswer) -> String {
        switch why {
        case .waits: "versiunea mai nouă așteaptă ca Ecran să se închidă"
        case .silent: "programul de instalare din Ecran nu a răspuns"
        case .not(.notHere): "Ecran nu poate pune o versiune mai nouă în locul său acolo unde se află"
        case .not(.notSigned): "pe Ecran care rulează nu l-a semnat nimeni, deci nu poate spune cine trebuie să fi semnat unul mai nou"
        case .not(.noRelease): "Ecran care rulează nu este o lansare"
        case .not(.notTheProjects): "lista acelei versiuni nu este semnată cu o cheie a proiectului"
        case .not(.notNewer): "acea versiune nu este mai nouă decât cea care rulează"
        case .not(.noImage): "lista acelei versiuni nu numește nicio imagine pentru Mac"
        case .not(.notTheImage): "fișierul nu este cel pe care îl numește lista semnată a proiectului și este descărcat din nou"
        case .not(.notOpened): "imaginea nu a putut fi deschisă"
        case .not(.noAppInIt): "în imagine nu este niciun Ecran"
        case .not(.notCopied): "Ecran cel nou nu a putut fi copiat lângă acesta"
        case .not(.notSignedAsThisOne): "macOS nu spune că Ecran cel nou a fost semnat de cine l-a semnat pe acesta"
        case .not(.notStarted): "programul de instalare al noului Ecran nu a putut fi pornit"
        }
    }
}
