import Domain
@testable import Phrasebook
import Testing

/// The words by device: a page that names the device the app runs on
/// names that one, in each language, and what the Apple TV's app says is
/// what it said before there was a second device.
///
/// The sentences below are made from the device, so they are no stored
/// constants of their pages, and `PhrasebookTests`' look through a
/// page's constants does not see them: they are held here by name.
@Suite struct DeviceWordsTests {
    private typealias Sentence = (name: String, said: @Sendable (Phrasebook) -> String, onAnAppleTV: String)

    /// Each fixed sentence that names the device or one of its keys,
    /// with what the Apple TV's app has always said there.
    private static let english: [Sentence] = [
        ("browse.finishedOnThisDevice", { $0.browse.finishedOnThisDevice }, "Finished on this Apple TV"),
        ("connection.onThisDevice", { $0.connection.onThisDevice }, "On this Apple TV"),
        ("player.tooManyPlays", { $0.player.tooManyPlays }, "This Apple TV already has two plays open. Waiting for one to end."),
        ("player.notStarting", { $0.player.notStarting }, "This version is not starting. Press Menu to go back and choose another."),
        ("player.serverRefused", { $0.player.serverRefused }, "The server refused this Apple TV. It may have to be connected to the server again."),
        ("player.versionRefused", { $0.player.versionRefused }, "The server does not give this version to this Apple TV. Try another one."),
        ("player.noRoom", { $0.player.noRoom }, "This Apple TV has no room to keep the file."),
        ("player.menuGoesBackToOtherVersions", { $0.player.menuGoesBackToOtherVersions }, "Press Menu to go back. The title's page lists the other versions."),
        ("player.playStartsItMenuStops", { $0.player.playStartsItMenuStops }, "Press play to start it now, or Menu to stop here."),
        ("player.menuKeepsWatching", { $0.player.menuKeepsWatching }, "Menu: keep watching"),
        ("player.menuWatchesTheCredits", { $0.player.menuWatchesTheCredits }, "Menu: watch the credits"),
        ("profiles.whatGoesWithIt", { $0.profiles.whatGoesWithIt }, "What this Apple TV remembers for this profile goes with it: what was watched, where each play stopped, its list, and the sound and subtitles chosen."),
        ("settings.serverIsForgotten", { $0.settings.serverIsForgotten }, "This Apple TV forgets the server. It will have to be connected to it again."),
        ("settings.inEverythingThatPlays", { $0.settings.inEverythingThatPlays }, "In everything that plays on this Apple TV."),
        ("settings.language", { $0.settings.language }, "Language, on this Apple TV"),
        ("settings.languageOfTheDevice", { $0.settings.languageOfTheDevice }, "The Apple TV's own language, until one is chosen here."),
        ("settings.stillWatching", { $0.settings.stillWatching }, "Long sittings, on this Apple TV"),
        ("settings.mobileData", { $0.settings.mobileData }, "Mobile data, on this Apple TV"),
        ("settings.notOnWiFi", { $0.settings.notOnWiFi }, "This Apple TV is not on Wi-Fi. A film can be several gigabytes."),
        ("settings.connectionDetails", { $0.settings.connectionDetails }, "Connection details, on this Apple TV"),
        ("settings.onThisDevice", { $0.settings.onThisDevice }, "On this Apple TV"),
        ("setup.noServerFoundYet", { $0.setup.noServerFoundYet }, "No server found yet. It has to be running, and on the same network as this Apple TV."),
        ("setup.pairThisDevice", { $0.setup.pairThisDevice }, "Pair this Apple TV"),
        ("setup.whyAnotherAnswers", { $0.setup.whyAnotherAnswers }, "This Apple TV was not paired with it, and sent it nothing. If yours was set up anew, pair again. If not, check which network this Apple TV is on."),
    ]

    private static let romanian: [Sentence] = [
        ("browse.finishedOnThisDevice", { $0.browse.finishedOnThisDevice }, "Terminate pe acest Apple TV"),
        ("connection.onThisDevice", { $0.connection.onThisDevice }, "Pe acest Apple TV"),
        ("player.tooManyPlays", { $0.player.tooManyPlays }, "Acest Apple TV are deja două redări deschise. Se așteaptă să se termine una."),
        ("player.notStarting", { $0.player.notStarting }, "Această versiune nu pornește. Apasă Menu ca să te întorci și să alegi alta."),
        ("player.serverRefused", { $0.player.serverRefused }, "Serverul a refuzat acest Apple TV. Poate trebuie conectat din nou la server."),
        ("player.versionRefused", { $0.player.versionRefused }, "Serverul nu dă această versiune acestui Apple TV. Încearcă alta."),
        ("player.noRoom", { $0.player.noRoom }, "Acest Apple TV nu are loc să păstreze fișierul."),
        ("player.menuGoesBackToOtherVersions", { $0.player.menuGoesBackToOtherVersions }, "Apasă Menu ca să te întorci. Pagina titlului arată celelalte versiuni."),
        ("player.playStartsItMenuStops", { $0.player.playStartsItMenuStops }, "Apasă redare ca să înceapă acum sau Menu ca să te oprești aici."),
        ("player.menuKeepsWatching", { $0.player.menuKeepsWatching }, "Menu: continuă vizionarea"),
        ("player.menuWatchesTheCredits", { $0.player.menuWatchesTheCredits }, "Menu: vezi genericul"),
        ("profiles.whatGoesWithIt", { $0.profiles.whatGoesWithIt }, "Odată cu el dispare ce reține acest Apple TV pentru acest profil: ce s-a vizionat, unde s-a oprit fiecare redare, lista lui și ce sunet și subtitrare au fost alese."),
        ("settings.serverIsForgotten", { $0.settings.serverIsForgotten }, "Acest Apple TV uită serverul. Va trebui conectat din nou la el."),
        ("settings.inEverythingThatPlays", { $0.settings.inEverythingThatPlays }, "În tot ce se redă pe acest Apple TV."),
        ("settings.language", { $0.settings.language }, "Limbă, pe acest Apple TV"),
        ("settings.languageOfTheDevice", { $0.settings.languageOfTheDevice }, "Limba acestui Apple TV, până când alegi una aici."),
        ("settings.stillWatching", { $0.settings.stillWatching }, "Vizionări lungi, pe acest Apple TV"),
        ("settings.mobileData", { $0.settings.mobileData }, "Date mobile, pe acest Apple TV"),
        ("settings.notOnWiFi", { $0.settings.notOnWiFi }, "Acest Apple TV nu este conectat la Wi-Fi. Un film poate avea câțiva GB."),
        ("settings.connectionDetails", { $0.settings.connectionDetails }, "Detalii despre conexiune, pe acest Apple TV"),
        ("settings.onThisDevice", { $0.settings.onThisDevice }, "Pe acest Apple TV"),
        ("setup.noServerFoundYet", { $0.setup.noServerFoundYet }, "Încă nu s-a găsit niciun server. Trebuie să fie pornit și în aceeași rețea cu acest Apple TV."),
        ("setup.pairThisDevice", { $0.setup.pairThisDevice }, "Asociază acest Apple TV"),
        ("setup.whyAnotherAnswers", { $0.setup.whyAnotherAnswers }, "Acest Apple TV nu a fost asociat cu el și nu i-a trimis nimic. Dacă al tău a fost instalat din nou, asociază din nou. Dacă nu, verifică la ce rețea este conectat acest Apple TV."),
    ]

    private static let books: [(language: AppLanguage, sentences: [Sentence])] = [(.english, english), (.romanian, romanian)]

    /// The sentences that name a key of the device, of those above: the
    /// remote's Menu and play, a keyboard's Esc and Space.
    private static let ofAKey: Set<String> = ["player.notStarting", "player.menuGoesBackToOtherVersions", "player.playStartsItMenuStops",
                                              "player.menuKeepsWatching", "player.menuWatchesTheCredits"]

    /// Each sentence that says what a hand does, with what the Apple
    /// TV's app has always said there: of a remote. Another device's
    /// says it of what a hand does there.
    private static let englishHands: [Sentence] = [
        ("myList.howToAdd", { $0.myList.howToAdd }, "Hold a poster, or press My List on a title's page, to put it here."),
        ("profiles.holdToChange", { $0.profiles.holdToChange }, "Hold a profile to change its picture or name, or to remove it."),
        ("profiles.menuGoesBackWithoutSaving", { $0.profiles.menuGoesBackWithoutSaving }, "Menu goes back without saving."),
        ("settings.samePanelWhilePlaying", { $0.settings.samePanelWhilePlaying }, "While something plays, press the centre and choose Subtitles for the same choices."),
        ("settings.intros, not skipped", { $0.settings.intros(skippedByThemselves: false) }, "A press of Skip intro goes past one. Nothing is skipped by itself."),
        ("settings.intros, skipped", { $0.settings.intros(skippedByThemselves: true) }, "Skipped by themselves, where the file or the server knows where the intro is. A recap still waits for a press."),
        ("settings.stillWatching, asked", { $0.settings.stillWatching(asks: true) }, "After three episodes and an hour and a half with nobody touching the remote, the next episode waits and the screen asks whether anybody is still watching."),
    ]

    private static let romanianHands: [Sentence] = [
        ("myList.howToAdd", { $0.myList.howToAdd }, "Ține apăsat pe un poster sau apasă Lista mea pe pagina unui titlu ca să îl pui aici."),
        ("profiles.holdToChange", { $0.profiles.holdToChange }, "Ține apăsat pe un profil ca să îi schimbi poza sau numele ori ca să îl elimini."),
        ("profiles.menuGoesBackWithoutSaving", { $0.profiles.menuGoesBackWithoutSaving }, "Menu te duce înapoi fără să salveze."),
        ("settings.samePanelWhilePlaying", { $0.settings.samePanelWhilePlaying }, "În timpul redării, apasă pe centru și alege Subtitrare pentru aceleași opțiuni."),
        ("settings.intros, not skipped", { $0.settings.intros(skippedByThemselves: false) }, "O apăsare pe „Sari peste intro” trece de el. Nimic nu este sărit automat."),
        ("settings.intros, skipped", { $0.settings.intros(skippedByThemselves: true) }, "Sărit automat, acolo unde fișierul sau serverul știe unde este. Un rezumat așteaptă în continuare o apăsare."),
        ("settings.stillWatching, asked", { $0.settings.stillWatching(asks: true) }, "După trei episoade și o oră și jumătate în care nimeni nu a atins telecomanda, episodul următor așteaptă și ecranul întreabă dacă se mai uită cineva."),
    ]

    private static let hands: [(language: AppLanguage, sentences: [Sentence])] = [(.english, englishHands), (.romanian, romanianHands)]

    @Test func anAppleTVSaysEverySentenceAsItAlwaysDid() {
        for (language, sentences) in Self.books {
            let book = Phrasebook.of(language)
            for sentence in sentences {
                #expect(sentence.said(book) == sentence.onAnAppleTV, "\(language) \(sentence.name)")
            }
        }
        // And the ones that hold a name or a number.
        let english = Phrasebook.english, romanian = Phrasebook.romanian
        #expect(english.profiles.holdsAtMost(6) == "This Apple TV holds 6 profiles at most.")
        #expect(romanian.profiles.holdsAtMost(6) == "Acest Apple TV ține cel mult 6 profiluri.")
        #expect(english.settings.inEverythingThatPlays(for: "Ana") == "For Ana, in everything that plays on this Apple TV.")
        #expect(romanian.settings.inEverythingThatPlays(for: "Ana") == "Pentru Ana, în tot ce se redă pe acest Apple TV.")
        #expect(english.settings.onThisDevice(for: "Ana") == "For Ana, on this Apple TV")
        #expect(romanian.settings.onThisDevice(for: "Ana") == "Pentru Ana, pe acest Apple TV")
        #expect(english.setup.noLongerPaired(with: "Ecran") == "This Apple TV is no longer paired with Ecran")
        #expect(romanian.setup.noLongerPaired(with: "Ecran") == "Acest Apple TV nu mai este asociat cu Ecran")
        #expect(english.failures.sentence(.notPaired, from: .server) == "This Apple TV is no longer paired with the server.")
        #expect(romanian.failures.sentence(.notPaired, from: .server) == "Acest Apple TV nu mai este asociat cu serverul.")
    }

    /// The line of a play is read aloud with what moves along it: the
    /// arrows of a remote and of a keyboard, as it always was.
    @Test func theLinesHintIsOfArrowsWhereThereAreArrows() {
        for device in [Device.appleTV, .mac] {
            #expect(Phrasebook.of(.english, on: device).player.lineHint == "Left and right: 10 seconds back and forward; held down, further")
            #expect(Phrasebook.of(.romanian, on: device).player.lineHint == "Stânga și dreapta: 10 secunde înapoi și înainte; ținut apăsat, mai departe")
        }
    }

    @Test func whereNobodySaysTheDeviceItIsTheAppleTV() {
        #expect(Phrasebook.of(.english).setup.pairThisDevice == Phrasebook.of(.english, on: .appleTV).setup.pairThisDevice)
        #expect(Phrasebook.english.setup.pairThisDevice == "Pair this Apple TV")
        #expect(Phrasebook.romanian.setup.pairThisDevice == "Asociază acest Apple TV")
    }

    @Test func aMacSaysMacAndItsOwnKeysInEverySentenceMadeForTheDevice() {
        for (language, sentences) in Self.books {
            let book = Phrasebook.of(language, on: .mac)
            for sentence in sentences {
                let said = sentence.said(book)
                #expect(!said.contains("Apple TV") && !said.contains("Menu"), "\(language) \(sentence.name): \(said)")
                #expect(said.contains("Mac") || said.contains("Esc"), "\(language) \(sentence.name): \(said)")
                #expect(said != sentence.onAnAppleTV, "\(language) \(sentence.name)")
            }
        }
        let english = Phrasebook.of(.english, on: .mac), romanian = Phrasebook.of(.romanian, on: .mac)
        #expect(english.setup.pairThisDevice == "Pair this Mac" && romanian.setup.pairThisDevice == "Asociază acest Mac")
        #expect(english.settings.languageOfTheDevice == "The Mac's own language, until one is chosen here.")
        #expect(romanian.settings.languageOfTheDevice == "Limba acestui Mac, până când alegi una aici.")
        #expect(romanian.player.versionRefused == "Serverul nu dă această versiune acestui Mac. Încearcă alta.")
        #expect(english.player.playStartsItMenuStops == "Press Space to start it now, or Esc to stop here.")
        #expect(romanian.player.playStartsItMenuStops == "Apasă Spațiu ca să înceapă acum sau Esc ca să te oprești aici.")
        #expect(english.player.menuWatchesTheCredits == "Esc: watch the credits" && romanian.player.menuWatchesTheCredits == "Esc: vezi genericul")
        #expect(english.profiles.holdsAtMost(6) == "This Mac holds 6 profiles at most.")
        #expect(romanian.setup.noLongerPaired(with: "Ecran") == "Acest Mac nu mai este asociat cu Ecran")
        #expect(english.failures.sentence(.notPaired, from: .server) == "This Mac is no longer paired with the server.")
    }

    @Test func anAppleTVSaysWhatAHandDoesAsItAlwaysDid() {
        for (language, sentences) in Self.hands {
            let book = Phrasebook.of(language)
            for sentence in sentences {
                #expect(sentence.said(book) == sentence.onAnAppleTV, "\(language) \(sentence.name)")
            }
        }
    }

    /// No sentence of a Mac's speaks of a remote: of holding, of a
    /// press, of Menu, of the centre.
    @Test func aMacSaysWhatAHandDoesOfAPointerAndAKeyboard() {
        let ofARemote = ["Hold", "hold", "press", "Press", "Menu", "remote", "centre",
                         "apăsat", "apasă", "Apasă", "apăsare", "telecomand", "centru"]
        for (language, sentences) in Self.hands {
            let book = Phrasebook.of(language, on: .mac)
            for sentence in sentences {
                let said = sentence.said(book)
                #expect(said != sentence.onAnAppleTV, "\(language) \(sentence.name)")
                for word in ofARemote {
                    #expect(!said.contains(word), "\(language) \(sentence.name) says \"\(word)\" on a Mac: \(said)")
                }
            }
        }
        let english = Phrasebook.of(.english, on: .mac), romanian = Phrasebook.of(.romanian, on: .mac)
        #expect(english.myList.howToAdd == "Right-click a poster, or click My List on a title's page, to put it here.")
        #expect(romanian.myList.howToAdd == "Dă clic dreapta pe un poster sau dă clic pe Lista mea pe pagina unui titlu ca să îl pui aici.")
        #expect(english.profiles.menuGoesBackWithoutSaving == "Esc goes back without saving.")
        #expect(english.settings.intros(skippedByThemselves: false) == "A click on Skip intro goes past one. Nothing is skipped by itself.")
        #expect(romanian.settings.intros(skippedByThemselves: false) == "Un clic pe „Sari peste intro” trece de el. Nimic nu este sărit automat.")
        #expect(english.settings.stillWatching(asks: true).contains("nobody touching the keyboard or the pointer"))
        // The same choices, by the names the player gives them.
        for book in [english, romanian] {
            #expect(book.settings.samePanelWhilePlaying.contains(book.player.subtitles))
            #expect(book.settings.samePanelWhilePlaying.contains(book.menus.playback))
        }
    }

    /// An iPhone and an iPad each say their own name, and of no other
    /// device's keys: no remote's Menu, no keyboard's Esc.
    @Test func anIPhoneAndAnIPadSayTheirOwnNameInEverySentenceMadeForTheDevice() {
        for (device, name) in [(Device.iPhone, "iPhone"), (.iPad, "iPad")] {
            for (language, sentences) in Self.books {
                let book = Phrasebook.of(language, on: device)
                let back = language == .english ? "Back" : "Înapoi"
                for sentence in sentences {
                    let said = sentence.said(book)
                    for other in ["Apple TV", "Mac", "Menu", "Esc", device == .iPhone ? "iPad" : "iPhone"] {
                        #expect(!said.contains(other), "\(language) \(sentence.name) says \"\(other)\" on an \(name): \(said)")
                    }
                    if Self.ofAKey.contains(sentence.name) {
                        // What a remote or a keyboard has a key for is a
                        // button on a screen that is touched: no key is named.
                        for key in [back, "Press", "Apasă", "Play", "Redare"] {
                            #expect(!said.contains(key), "\(language) \(sentence.name) names a key on an \(name): \(said)")
                        }
                    } else {
                        #expect(said.contains(name), "\(language) \(sentence.name): \(said)")
                    }
                    #expect(said != sentence.onAnAppleTV, "\(language) \(sentence.name)")
                }
            }
            let english = Phrasebook.of(.english, on: device), romanian = Phrasebook.of(.romanian, on: device)
            #expect(english.player.notStarting == "This version is not starting. Go back and choose another.")
            #expect(romanian.player.notStarting == "Această versiune nu pornește. Întoarce-te și alege alta.")
            #expect(english.player.menuKeepsWatching == "Keep watching" && romanian.player.menuKeepsWatching == "Continuă vizionarea")
            #expect(english.player.menuWatchesTheCredits == "Watch the credits" && romanian.player.menuWatchesTheCredits == "Vezi genericul")
            #expect(english.player.lineHint == "Drag along the line to go to another place")
            #expect(romanian.player.lineHint == "Trage de-a lungul liniei ca să ajungi în alt loc")
            #expect(english.setup.pairThisDevice == "Pair this \(name)" && romanian.setup.pairThisDevice == "Asociază acest \(name)")
            #expect(english.settings.languageOfTheDevice == "The \(name)'s own language, until one is chosen here.")
            #expect(romanian.settings.languageOfTheDevice == "Limba acestui \(name), până când alegi una aici.")
            #expect(english.profiles.holdsAtMost(6) == "This \(name) holds 6 profiles at most.")
            #expect(romanian.setup.noLongerPaired(with: "Ecran") == "Acest \(name) nu mai este asociat cu Ecran")
            #expect(english.failures.sentence(.notPaired, from: .server) == "This \(name) is no longer paired with the server.")
            #expect(english.setup.noServerFoundYet == "No server found yet. It has to be running, and on the same network as this \(name).")
        }
    }

    /// What a hand does on a screen that is touched is said of a
    /// finger: of no remote's press and no pointer's click.
    @Test func anIPhoneAndAnIPadSayWhatAHandDoesOfAFinger() {
        let ofAnother = ["press", "Press", "Menu", "remote", "click", "Click", "Esc", "pointer", "keyboard",
                         "apasă", "Apasă", "apăsare", "telecomand", "clic", "Clic", "cursor", "tastatur"]
        for device in [Device.iPhone, .iPad] {
            let english = Phrasebook.of(.english, on: device), romanian = Phrasebook.of(.romanian, on: device)
            #expect(english.myList.howToAdd == "Touch and hold a poster, or tap My List on a title's page, to put it here.")
            #expect(romanian.myList.howToAdd == "Ține apăsat pe un poster sau atinge Lista mea pe pagina unui titlu ca să îl pui aici.")
            #expect(english.settings.intros(skippedByThemselves: false) == "A tap on Skip intro goes past one. Nothing is skipped by itself.")
            #expect(romanian.settings.intros(skippedByThemselves: false) == "O atingere pe „Sari peste intro” trece de el. Nimic nu este sărit automat.")
            #expect(english.settings.intros(skippedByThemselves: true).hasSuffix("A recap still waits for a tap."))
            #expect(romanian.settings.intros(skippedByThemselves: true).hasSuffix("Un rezumat așteaptă în continuare o atingere."))
            #expect(english.settings.stillWatching(asks: true).contains("nobody touching the screen"))
            #expect(romanian.settings.stillWatching(asks: true).contains("nimeni nu a atins ecranul"))
            // Who is watching is a menu behind their picture, and the
            // subtitles' choices are a button of the player's bar: no
            // profile is held, and there is no centre to press.
            #expect(english.profiles.holdToChange == "The menu behind the picture of whoever is watching changes their picture or name, or removes the profile.")
            #expect(romanian.profiles.holdToChange == "Meniul din spatele pozei celui care se uită îi schimbă poza sau numele ori elimină profilul.")
            #expect(english.settings.samePanelWhilePlaying == "While something plays, the same choices are under Subtitles, in the player's bar.")
            #expect(romanian.settings.samePanelWhilePlaying == "În timpul redării, aceleași opțiuni sunt la Subtitrare, în bara playerului.")
            for book in [english, romanian] {
                #expect(book.settings.samePanelWhilePlaying.contains(book.player.subtitles))
                for said in [book.profiles.holdToChange, book.settings.samePanelWhilePlaying] {
                    for word in ["Hold", "hold", "centre", "apăsat", "centru", "Playback", "meniul Redare"] {
                        #expect(!said.contains(word), "\(device) says \"\(word)\": \(said)")
                    }
                }
                for said in [book.myList.howToAdd, book.settings.intros(skippedByThemselves: false),
                             book.settings.intros(skippedByThemselves: true), book.settings.stillWatching(asks: true),
                             book.profiles.holdToChange, book.settings.samePanelWhilePlaying] {
                    for word in ofAnother {
                        #expect(!said.contains(word), "\(device) says \"\(word)\": \(said)")
                    }
                }
            }
        }
    }

    /// The server's page, where the code is typed, is opened on another
    /// device from an Apple TV and beside the app on a Mac; on an iPhone
    /// and an iPad it opens on the device itself, over the app, and the
    /// page that shows the code says so and has a button that copies it.
    /// Nothing offers a password by itself in a page an app shows, so each
    /// device that shows the server's page says its own way to a password
    /// manager, and one that shows no page says none.
    @Test func howAPasswordManagerIsReachedIsSaidAsItIsOnEachDevice() {
        for device in Device.allCases {
            let english = Phrasebook.of(.english, on: device).setup.passwordManagersWay
            let romanian = Phrasebook.of(.romanian, on: device).setup.passwordManagersWay
            switch device {
            case .appleTV:
                #expect(english == nil && romanian == nil)
            case .mac:
                #expect(english == "Make a password in your password manager and paste it into both fields. Nothing offers one in this window.")
                #expect(romanian == "Creează o parolă în managerul tău de parole și lipește-o în ambele câmpuri. În această fereastră nu se oferă niciuna.")
            case .iPhone, .iPad:
                #expect(english == "Your password manager is behind the key over the keyboard.")
                #expect(romanian == "Managerul tău de parole este în spatele tastei de deasupra tastaturii.")
            }
        }
    }

    @Test func whereTheCodeIsTypedIsSaidAsItIsOnEachDevice() {
        for device in Device.allCases {
            let english = Phrasebook.of(.english, on: device), romanian = Phrasebook.of(.romanian, on: device)
            #expect(device.isTouched == (device == .iPhone || device == .iPad))
            #expect(english.setup.onAPhoneOrComputerOpen == (device.isTouched ? "In a browser, open" : "On a phone or computer, open"))
            #expect(romanian.setup.onAPhoneOrComputerOpen == (device.isTouched ? "Într-un browser, deschide" : "Pe un telefon sau calculator, deschide"))
            #expect(english.setup.copyTheCode == "Copy the code" && romanian.setup.copyTheCode == "Copiază codul")
            #expect(english.setup.codeCopied == "Copied" && romanian.setup.codeCopied == "Copiat")
        }
    }

    /// At an address of the home's the page names the ways to the server's
    /// pages: the settings' button by its very words, and no address, which
    /// the page's model says after the last of them.
    @Test func atHomeTheWaysToTheServersPagesAreSaidTheSameOnEveryDevice() {
        for device in Device.allCases {
            for book in [Phrasebook.of(.english, on: device), Phrasebook.of(.romanian, on: device)] {
                #expect(book.setup.thePagesOpenInEcran.contains(book.settings.manageThisServer))
                #expect(book.setup.typeThisCodeAtThePages.contains("Devices") && book.setup.typeThisCodeAtThePages.contains("Pair a device"))
                for sentence in [book.setup.typeThisCodeAtThePages, book.setup.thePagesOpenInEcran, book.setup.orOnTheServersOwnMachine] {
                    #expect(!sentence.isEmpty && !sentence.contains("http") && !sentence.contains("localhost"))
                }
            }
            let english = Phrasebook.of(.english, on: device), romanian = Phrasebook.of(.romanian, on: device)
            #expect(english.setup.typeThisCodeAtThePages == "Type this code at the server's pages, under Devices, then Pair a device")
            #expect(english.setup.orOnTheServersOwnMachine == "Or in a browser on the server's own machine, at")
            #expect(romanian.setup.orOnTheServersOwnMachine == "Sau într-un browser pe calculatorul serverului, la")
            #expect(romanian.setup.thePagesOpenInEcran != english.setup.thePagesOpenInEcran)
        }
    }

    @Test func noSentenceOfWhatAHandDoesIsEmptyOrLeftInEnglish() {
        for device in Device.allCases {
            let english = Phrasebook.of(.english, on: device), romanian = Phrasebook.of(.romanian, on: device)
            for (inEnglish, inRomanian) in zip(Self.englishHands, Self.romanianHands) {
                #expect(inEnglish.name == inRomanian.name)
                #expect(!inEnglish.said(english).trimmingCharacters(in: .whitespaces).isEmpty, "English \(inEnglish.name)")
                #expect(inRomanian.said(romanian) != inEnglish.said(english), "Romanian \(inRomanian.name) is the English sentence")
            }
        }
    }

    /// Made from the device, a sentence is still there in each language,
    /// and Romanian's is not the English one.
    @Test func noSentenceMadeForTheDeviceIsEmptyOrLeftInEnglish() {
        for device in Device.allCases {
            let english = Phrasebook.of(.english, on: device), romanian = Phrasebook.of(.romanian, on: device)
            for (inEnglish, inRomanian) in zip(Self.english, Self.romanian) {
                #expect(inEnglish.name == inRomanian.name)
                #expect(!inEnglish.said(english).trimmingCharacters(in: .whitespaces).isEmpty, "English \(inEnglish.name)")
                #expect(!inRomanian.said(romanian).trimmingCharacters(in: .whitespaces).isEmpty, "Romanian \(inRomanian.name)")
                #expect(inRomanian.said(romanian) != inEnglish.said(english), "Romanian \(inRomanian.name) is the English sentence")
            }
        }
    }

    /// What the Apple TV alone has (its own keyboard, its setting that
    /// matches the TV to a film) or alone says (that it shows no page to
    /// make a server somebody's at) is said of the Apple TV in so many
    /// words, whichever device the phrasebook is for: no other device's
    /// app shows those sentences.
    @Test func whatTheAppleTVAloneHasNamesIt() {
        for language in AppLanguage.allCases {
            for device in Device.allCases where device != .appleTV {
                let book = Phrasebook.of(language, on: device)
                for said in [book.settings.tvDoesNotFollow, book.settings.searchKeyboard, book.settings.tvMatching, book.setup.makeItYoursElsewhere] {
                    #expect(said.contains("Apple TV"), "\(language) on \(device): \(said)")
                }
            }
        }
    }

    /// Nothing else differs by device: every stored sentence of every
    /// page is the same in each device's phrasebook as in the Apple TV's.
    @Test func nothingElseDiffersByDevice() {
        func constants(of page: Any) -> [String: String] {
            var found: [String: String] = [:]
            for child in Mirror(reflecting: page).children {
                if let label = child.label, let text = child.value as? String { found[label] = text }
            }
            return found
        }
        for language in AppLanguage.allCases {
            for device in Device.allCases where device != .appleTV {
                let tv = Phrasebook.of(language, on: .appleTV), other = Phrasebook.of(language, on: device)
                let pages: [(Any, Any)] = [(tv.common, other.common), (tv.sections, other.sections), (tv.browse, other.browse), (tv.search, other.search),
                                           (tv.myList, other.myList), (tv.title, other.title), (tv.versions, other.versions), (tv.player, other.player),
                                           (tv.tracks, other.tracks), (tv.connection, other.connection), (tv.settings, other.settings),
                                           (tv.profiles, other.profiles), (tv.setup, other.setup), (tv.failures, other.failures)]
                for (onTheTV, onAnother) in pages {
                    #expect(constants(of: onTheTV) == constants(of: onAnother), "\(language) \(type(of: onTheTV)) on \(device)")
                }
            }
        }
    }
}
