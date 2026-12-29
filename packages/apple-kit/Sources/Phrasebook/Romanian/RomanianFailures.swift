import Domain

struct RomanianFailures: FailurePhrases {
    let device: RomanianDevice

    func sentence(_ reason: Failure.Reason, from party: Failure.Party) -> String {
        // "Trakt" as a name, "serverul" with its article.
        let who = party == .sharing ? "Trakt" : "serverul"
        let capitalised = who.prefix(1).uppercased() + who.dropFirst()
        switch reason {
        case .titleNotAskable: return "\(capitalised) nu poate fi întrebat despre acest titlu."
        case .unknownTitle: return "\(capitalised) nu cunoaște acest titlu."
        case .rowNotAskable: return "\(capitalised) nu poate fi întrebat despre acest rând."
        case .searchNotSendable: return "Această căutare nu poate fi trimisă către \(who)."
        case .searchInterrupted: return "Căutarea a fost întreruptă."
        case .titleNotTellable: return "Serverului nu i se poate spune despre acest titlu."
        case .timedOut(let seconds): return "\(capitalised) nu a răspuns în \(seconds) s."
        case .unreachable(let why): return "Nu s-a putut ajunge la \(who): \(why)"
        case .notSecure(let host):
            return party == .server
                ? "Nu s-a putut face o conexiune sigură cu \(host). Certificatul lui poate fi expirat sau pentru alt nume: spune-i celui care administrează serverul."
                : "Nu s-a putut face o conexiune sigură cu \(host). Încearcă din nou mai târziu."
        case .status(let code): return "\(capitalised) a răspuns cu HTTP \(code)."
        case .unreadable: return "\(capitalised) a trimis un răspuns pe care aplicația nu îl poate citi."
        case .noneAnsweredIt: return "Nicio sursă a serverului nu a răspuns. Încearcă din nou peste puțin timp."
        case .signedOut: return "\(capitalised) nu mai acceptă această conectare. Conectează-te din nou."
        case .notKnownThere: return "\(capitalised) nu cunoaște acest film sau episod."
        case .accountLimit: return "Contul a atins o limită a abonamentului său la \(who)."
        case .appNotKnown: return "\(capitalised) nu cunoaște aplicația sub care a fost înregistrată această versiune. Verifică id-ul ei de client."
        case .notPaired: return "\(device.acestFirst) nu mai este asociat cu \(who)."
        case .guestOver: return "Timpul tău la acest server s-a încheiat. Cere-i celui care te-a invitat încă o zi."
        case .askedTooMuch: return "A fost prea mult deodată pentru acest server. Așteaptă puțin și încearcă din nou."
        case .anotherServer: return "La adresa unde era \(who) răspunde altul."
        }
    }

    let somethingUnexpected = "Ceva neașteptat nu a mers."
    // The server's pages are in English: the page is named as it is there.
    let noCatalogue = "Serverul acesta nu are încă un catalog."
    let noCatalogueWhatToDo = "Proprietarul lui adaugă o cheie pe pagina serverului, la „Catalogue”."
}
