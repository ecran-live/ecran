struct RomanianSetup: SetupPhrases {
    let device: RomanianDevice

    let connectToYourServer = "Conectează-te la serverul tău"
    let connect = "Conectează"

    let onYourNetwork = "În rețeaua ta"
    let lookingForServers = "Se caută servere…"
    var noServerFoundYet: String { "Încă nu s-a găsit niciun server. Trebuie să fie pornit și în aceeași rețea cu \(device.acest)." }
    let typeAnAddress = "Scrie o adresă"
    func asking(_ who: String) -> String { "Se întreabă \(who)…" }
    let notAnAddress = "Aceasta nu este o adresă. O adresă are patru numere cu puncte între ele, ca aceea cu care se deschide pagina serverului."
    func needsHTTPS(_ host: String) -> String { "\(host) nu este în rețeaua ta de acasă. O adresă din afara ei trebuie să înceapă cu https://" }
    func noServer(at who: String) -> String { "Niciun server Ecran nu răspunde la \(who)." }
    func speaksAnother(at who: String) -> String { "Serverul de la \(who) are altă versiune decât cea pe care o înțelege aplicația. Actualizează-l pe cel mai vechi dintre ele." }
    func notByThatName(_ host: String) -> String { "Serverul nu răspunde la numele \(host). Scrie adresa lui în numere." }

    var pairThisDevice: String { "Asociază \(device.acest)" }
    /// On an iPhone or an iPad the page is opened on the device itself.
    var onAPhoneOrComputerOpen: String { device.kind.isTouched ? "Într-un browser, deschide" : "Pe un telefon sau calculator, deschide" }
    // The server's page is in English: its words stand as they are there.
    let thenTypeThisCode = "Conectează-te, alege Devices, apoi Pair a device, și scrie acest cod"
    let typeThisCodeAtThePages = "Scrie acest cod în paginile serverului, la Devices, apoi Pair a device"
    let thePagesOpenInEcran = "Paginile serverului se deschid în Ecran pe un Mac, un iPhone sau un iPad al casei: în setările lui, „Administrează acest server…”"
    let orOnTheServersOwnMachine = "Sau într-un browser pe calculatorul serverului, la"
    let ifYouWereInvited = "Te-a invitat cineva? Scrie-l pe pagina deschisă de linkul primit."
    let orPointACamera = "Sau îndreaptă camera telefonului aici"
    let waitingForTheCode = "Se așteaptă scrierea codului"
    let thatWasAnotherCode = "Serverul a primit alt cod. Iată unul nou."
    func notAnswering(_ who: String) -> String { "\(who) nu răspunde. Pagina continuă să întrebe." }
    let chooseAnotherServer = "Alege alt server"
    let openTheServersPage = "Deschide pagina serverului"
    let copyTheCode = "Copiază codul"
    let codeCopied = "Copiat"

    let makeThisServerYours = "Fă acest server al tău"
    let typeTheServersWord = "Acest server nu are încă un proprietar. Scrie cuvântul pe care l-a spus la pornire: opt grupuri de câte patru litere și cifre, la sfârșitul instalării sau în jurnalul lui."
    let theServersWord = "Cuvântul serverului"
    let continueWithTheWord = "Continuă"
    let notTheServersWord = "Acesta nu este cuvântul serverului sau altcineva a răspuns în locul lui. Nu s-a mai trimis nimic."
    let takesNoWordNow = "Serverul nu mai primește niciun cuvânt acum. Pornește-l din nou pentru unul nou."
    func didNotAnswer(_ who: String) -> String { "\(who) nu a răspuns. Încearcă din nou." }
    /// Nothing offers a password by itself in a page an app shows: on a
    /// Mac one is made in the manager and pasted, on an iPhone or an iPad
    /// the manager is behind the keyboard's own key.
    var passwordManagersWay: String? {
        switch device.kind {
        case .mac: "Creează o parolă în managerul tău de parole și lipește-o în ambele câmpuri. În această fereastră nu se oferă niciuna."
        case .iPhone, .iPad: "Managerul tău de parole este în spatele tastei de deasupra tastaturii."
        case .appleTV: nil
        }
    }
    let noOwnerYet = "Acest server nu are încă un proprietar"
    /// The Apple TV's own, which shows no page: said of it in so many words.
    let makeItYoursElsewhere = "Fă-l al tău din Ecran pe un Mac, un iPhone sau un iPad, sau într-un browser pe calculatorul serverului. Acest Apple TV îi arată apoi codul."

    func noLongerPaired(with who: String) -> String { "\(device.acestFirst) nu mai este asociat cu \(who)" }
    let whyNoLongerPaired = "A fost scos din lista de dispozitive a serverului. Asociază-l din nou ca să vizionezi mai departe; ce ai vizionat este tot aici."
    func anotherAnswers(for who: String) -> String { "Alt server răspunde în locul lui \(who)" }
    var whyAnotherAnswers: String { "\(device.acestFirst) nu a fost asociat cu el și nu i-a trimis nimic. Dacă al tău a fost instalat din nou, asociază din nou. Dacă nu, verifică la ce rețea este conectat \(device.acest)." }
    let pairAgain = "Asociază din nou"
}
